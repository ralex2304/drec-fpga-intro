#!/usr/bin/env python3
"""Generate FP16 test vectors for a 4x4 systolic array.

Creates three $readmemh-compatible files:
    a.mem: rows of A, four FP16 values packed into one 64-bit word per line
    b.mem: columns of B, four FP16 values packed into one 64-bit word per line
    c.mem: rows of C = A * B, in the same packed format

Within each 64-bit word, element 0 occupies bits [15:0], element 1 bits
[31:16], element 2 bits [47:32], and element 3 bits [63:48]. Matrices are
written consecutively, so matrix m starts at line 4*m (zero-based).
"""

import argparse
from pathlib import Path

import numpy as np

SIZE = 4
EXP_BITS = 5
MANT_BITS = 10
EXP_MASK = (1 << EXP_BITS) - 1
MANT_MASK = (1 << MANT_BITS) - 1
BIAS = 15


def fp16_bits(value: np.float16) -> int:
    return int(np.asarray(value, dtype=np.float16).view(np.uint16))


def fp16_value(bits: int) -> np.float16:
    return np.asarray(bits, dtype=np.uint16).view(np.float16)


def fp16_mul(a: np.float16, b: np.float16) -> np.float16:
    """Match fp16mul, including its handling of subnormal operands."""
    a_bits = fp16_bits(a)
    b_bits = fp16_bits(b)
    result_sign = ((a_bits ^ b_bits) >> 15) & 1
    a_exp = (a_bits >> MANT_BITS) & EXP_MASK
    b_exp = (b_bits >> MANT_BITS) & EXP_MASK
    a_mant = a_bits & MANT_MASK
    b_mant = b_bits & MANT_MASK

    a_significand = (1 << MANT_BITS) | (a_mant if a_exp else 0)
    b_significand = (1 << MANT_BITS) | (b_mant if b_exp else 0)
    product = a_significand * b_significand
    product_shift = (product >> (2 * MANT_BITS + 1)) & 1
    normalized = (
        product >> 1 if product_shift else product
    ) & ((1 << (2 * MANT_BITS)) - 1)

    lsb = (normalized >> MANT_BITS) & 1
    guard = (normalized >> (MANT_BITS - 1)) & 1
    sticky = int(bool(normalized & ((1 << (MANT_BITS - 1)) - 1)))
    round_up = guard & (lsb | sticky)
    result_mant = ((normalized >> MANT_BITS) + round_up) & MANT_MASK
    exp_increment = int(bool(round_up and result_mant == 0))
    result_exp = (
        a_exp + b_exp - BIAS + product_shift + exp_increment
    ) & EXP_MASK

    if (a_exp == EXP_MASK and a_mant) or (b_exp == EXP_MASK and b_mant):
        result_exp = EXP_MASK
        result_mant = MANT_MASK
    elif a_exp == EXP_MASK or b_exp == EXP_MASK:
        result_exp = EXP_MASK
        result_mant = 0
    elif a_exp + b_exp < BIAS or result_exp == 0:
        result_exp = 0
        result_mant = 0

    return fp16_value((result_sign << 15) | (result_exp << MANT_BITS) | result_mant)


def fp16_add(a: np.float16, b: np.float16) -> np.float16:
    """Match the truncating, exponent-aligned addition in fp16add."""
    a_bits = fp16_bits(a)
    b_bits = fp16_bits(b)
    a_exp = (a_bits >> MANT_BITS) & EXP_MASK
    b_exp = (b_bits >> MANT_BITS) & EXP_MASK

    if a_exp >= b_exp:
        op1_bits, op2_bits = a_bits, b_bits
        exp_difference = a_exp - b_exp
    else:
        op1_bits, op2_bits = b_bits, a_bits
        exp_difference = b_exp - a_exp

    op1_sign = (op1_bits >> 15) & 1
    op2_sign = (op2_bits >> 15) & 1
    op1_exp = (op1_bits >> MANT_BITS) & EXP_MASK
    op1_mant = op1_bits & MANT_MASK
    op2_mant = op2_bits & MANT_MASK

    significand_width = 2 * MANT_BITS + 3
    op1_significand = (1 << (2 * MANT_BITS)) | (op1_mant << MANT_BITS)
    op2_significand = (
        (1 << (2 * MANT_BITS)) | (op2_mant << MANT_BITS)
    ) >> exp_difference
    op1_signed = -op1_significand if op1_sign else op1_significand
    op2_signed = -op2_significand if op2_sign else op2_significand
    signed_sum = op1_signed + op2_signed
    result_sign = int(signed_sum < 0)
    sum_magnitude = abs(signed_sum)

    if sum_magnitude:
        mantissa_shift = significand_width - 1 - sum_magnitude.bit_length()
    else:
        mantissa_shift = 0

    if mantissa_shift == 0:
        shifted_sum = (sum_magnitude >> 1) & ((1 << (2 * MANT_BITS)) - 1)
    else:
        shifted_sum = (
            (sum_magnitude & ((1 << (2 * MANT_BITS)) - 1))
            << (mantissa_shift - 1)
        ) & ((1 << (2 * MANT_BITS)) - 1)
    result_mant = (shifted_sum >> MANT_BITS) & MANT_MASK
    result_exp = (op1_exp + 1 - mantissa_shift) & EXP_MASK

    op1_nan = op1_exp == EXP_MASK and op1_mant
    op2_exp = (op2_bits >> MANT_BITS) & EXP_MASK
    op2_nan = op2_exp == EXP_MASK and op2_mant
    if op1_nan or op2_nan:
        result_exp = EXP_MASK
        result_mant = MANT_MASK
    elif op1_exp == EXP_MASK or op2_exp == EXP_MASK:
        result_exp = EXP_MASK
        result_mant = 0
    elif not sum_magnitude or op1_exp + 1 < mantissa_shift or result_exp == 0:
        result_exp = 0
        result_mant = 0

    return fp16_value((result_sign << 15) | (result_exp << MANT_BITS) | result_mant)


def pack_fp16_vector(values) -> str:
    """Pack four FP16 values into a 16-digit hexadecimal word."""
    if len(values) != SIZE:
        raise ValueError(f"Expected {SIZE} values, got {len(values)}")

    word = 0
    for index, value in enumerate(values):
        bits = int(np.asarray(value, dtype=np.float16).view(np.uint16))
        word |= bits << (16 * index)
    return f"{word:016x}"


def multiply_fp16_accumulate(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """Reference product using the PE's operation and operand order."""
    c = np.zeros((SIZE, SIZE), dtype=np.float16)
    for row in range(SIZE):
        for col in range(SIZE):
            accumulator = np.float16(0.0)
            for k in range(SIZE):
                product = fp16_mul(a[row, k], b[k, col])
                accumulator = fp16_add(product, accumulator)
            c[row, col] = accumulator
    return c


def generate(count: int, seed: int, ratio: int):
    rng = np.random.default_rng(seed)

    # Small finite values reduce the chance of overflow in the FP16 reference.
    a_matrices = rng.uniform(-2.0, 2.0, (count, SIZE, SIZE)).astype(np.float16)
    b_matrices = rng.uniform(-2.0, 2.0, ((count + ratio - 1) // ratio, SIZE, SIZE)).astype(np.float16)

    c_matrices = np.stack([
        multiply_fp16_accumulate(a, b_matrices[i // ratio])
        for i, a in enumerate(a_matrices)
    ])

    return a_matrices, b_matrices, c_matrices


def write_vectors(path: Path, matrices: np.ndarray, vectors: str, reverse_elems: bool=False) -> None:
    """Write matrix rows or columns, one packed vector per line."""
    lines = []
    for matrix in matrices:
        ordered = matrix if vectors == "rows" else matrix.T
        if reverse_elems:
            ordered = ordered[:, ::-1]
        lines.extend(pack_fp16_vector(vector) for vector in ordered)
    path.write_text("\n".join(lines) + "\n", encoding="ascii")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "-n", "--num-matrices", type=int, default=16,
        help="number of matrix pairs to generate (default: 16)",
    )
    parser.add_argument(
        "--seed", type=int, default=1,
        help="random seed for reproducible vectors (default: 1)",
    )
    parser.add_argument(
        "-o", "--output-dir", type=Path, default=Path("."),
        help="output directory (default: current directory)",
    )
    parser.add_argument(
        "-r", "--ratio", type=int, default=1,
        help="b matrix repeat ratio",
    )
    args = parser.parse_args()

    if args.num_matrices <= 0:
        parser.error("--num-matrices must be positive")

    if args.ratio < 1:
        parser.error("--ratio must be >= 1")

    args.output_dir.mkdir(parents=True, exist_ok=True)
    a, b, c = generate(args.num_matrices, args.seed, args.ratio)

    write_vectors(args.output_dir / "a.mem", a, "rows")
    write_vectors(args.output_dir / "b.mem", b, "columns")
    write_vectors(args.output_dir / "c.mem", c, "rows", reverse_elems=True)

    vector_count = args.num_matrices * SIZE
    print(
        f"Generated {args.num_matrices} matrix pairs ({vector_count} lines per file) "
        f"in {args.output_dir.resolve()}"
    )


if __name__ == "__main__":
    main()
