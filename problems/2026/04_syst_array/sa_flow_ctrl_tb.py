import logging
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Combine, RisingEdge
from cocotb.queue import Queue
import random
import numpy as np
from itertools import repeat
import importlib
import sys
from pathlib import Path

parent_dir = str(Path(__file__).resolve().parent.parent)
if parent_dir not in sys.path:
    sys.path.insert(0, parent_dir)

syst_gen = importlib.import_module("02_syst_array.tb.fp16_systolic_gen")

SEED = 100500

SIZE = 4
NR_ITERS = 1000

B_RENEW_PROBABILITY = 0.1

def gen_rand_bit(rate=1.0):
    while True:
        yield int(random.randint(0, 1000-1) < rate*1000/2)

class TB:
    def __init__(self, dut):
        self.dut = dut
        self.logger = logging.getLogger("tb")
        self.logger.setLevel(logging.INFO)

        self.sender_pause = (lambda: repeat(True))()
        self.reciever_pause = (lambda: repeat(True))()

        clock = Clock(dut.clk, 1, unit="ns").start(start_high=False)
        cocotb.start_soon(clock)

        self.queue = Queue()

    async def reset(self):
        self.dut.i_a_vld.value = 0
        self.dut.i_b_vld.value = 0
        self.dut.i_c_rdy.value = 0

        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def send_a(self, a):
        a = [syst_gen.pack_fp16_vector(vector) for vector in a]

        for row in a:
            val = int(row, 16)

            self.dut.i_ab.value = val
            while True:
                self.dut.i_a_vld.value = 1 if next(self.sender_pause) else 0
                await RisingEdge(self.dut.clk)
                if self.dut.i_a_vld.value == 1 and self.dut.o_a_rdy.value == 1:
                    self.dut.i_a_vld.value = 0
                    break

    async def send_b(self, b):
        b = [syst_gen.pack_fp16_vector(vector) for vector in b.T]

        for col in b:
            val = int(col, 16)

            self.dut.i_ab.value = val
            while True:
                vld = 1 if next(self.sender_pause) else 0
                self.dut.i_b_vld.value = vld
                await RisingEdge(self.dut.clk)
                if vld:
                    self.dut.i_b_vld.value = 0
                    break

    async def recieve_c(self):
        c = np.zeros((SIZE, SIZE), dtype=np.float16)
        for i in range(SIZE):
            while True:
                self.dut.i_c_rdy.value = 1 if next(self.reciever_pause) else 0
                await RisingEdge(self.dut.clk)
                if self.dut.i_c_rdy.value == 1 and self.dut.o_c_vld.value == 1:
                    val = int(self.dut.o_c.value)
                    vector = []
                    for _ in range(SIZE):
                        vector.append(np.uint16(val & 0xFFFF).view(np.float16))
                        val = val >> 16

                    for j in range(SIZE):
                        c[i, j] = vector[-j-1]
                    break
        return c

    async def sender(self):
        rng = np.random.default_rng(SEED)
        b = None
        for i in range(NR_ITERS):
            if b is None:
                b = rng.uniform(-2.0, 2.0, (SIZE, SIZE)).astype(np.float16)
                await self.send_b(b)

            a = rng.uniform(-2.0, 2.0, (SIZE, SIZE)).astype(np.float16)
            await self.send_a(a)

            c = syst_gen.multiply_fp16_accumulate(a, b)

            await self.queue.put((i, a, b, c))

            if random.randint(0, 999) < B_RENEW_PROBABILITY*1000:
                b = None

    async def reciever(self):
        for i in range(NR_ITERS):
            c = await self.recieve_c()

            ans_i, _, _, ans_c = await self.queue.get()
            assert np.array_equal(c, ans_c)
            assert i == ans_i

    async def test(self):
        sender = cocotb.start_soon(self.sender())
        reciever = cocotb.start_soon(self.reciever())

        await Combine(sender, reciever)

        for _ in range(1000):
            await RisingEdge(self.dut.clk)
            assert self.dut.o_c_vld.value == 0

@cocotb.test()
async def simple_test(dut):
    tb = TB(dut)

    await tb.reset()

    await tb.test()

@cocotb.test()
async def backpressure_test(dut):
    tb = TB(dut)
    tb.sender_pause   = gen_rand_bit()
    tb.reciever_pause = gen_rand_bit(0.75)

    await tb.reset()

    await tb.test()

@cocotb.test()
async def idle_test(dut):
    tb = TB(dut)
    tb.sender_pause   = gen_rand_bit(0.75)
    tb.reciever_pause = gen_rand_bit()

    await tb.reset()

    await tb.test()

@cocotb.test()
async def stress_test(dut):
    tb = TB(dut)
    tb.sender_pause   = gen_rand_bit()
    tb.reciever_pause = gen_rand_bit()

    await tb.reset()

    await tb.test()

