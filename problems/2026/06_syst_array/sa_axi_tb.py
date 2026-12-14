import logging
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Combine, RisingEdge, Timer
from cocotb.queue import Queue
import random
from cocotbext.axi import AxiBus, AxiRam, AxiLiteBus, AxiLiteMaster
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

CTRL_REG   = 0x00
A_ADDR_REG = 0x08
B_ADDR_REG = 0x10
C_ADDR_REG = 0x18
C_CNT_REG  = 0x20

def gen_rand_bit():
    while True:
        yield random.randint(0, 1)

class TB:
    def __init__(self, dut):
        self.dut = dut
        self.logger = logging.getLogger("tb")
        self.logger.setLevel(logging.INFO)

        logging.getLogger("cocotb.sa_axi_top.m").setLevel(logging.WARN)
        self.axi_ram = AxiRam(
                AxiBus.from_prefix(self.dut, "m"),
                self.dut.clk,
                self.dut.rst_n,
                reset_active_level=False,
                size=2**16,
        )
        self.addr_set = set()

        logging.getLogger("cocotb.sa_axi_top.s").setLevel(logging.WARN)
        self.axil = AxiLiteMaster(
                AxiLiteBus.from_prefix(self.dut, "s"),
                self.dut.clk,
                self.dut.rst_n,
                reset_active_level=False,
        )

        clock = Clock(dut.clk, 1, unit="ns").start(start_high=False)
        cocotb.start_soon(clock)

        self.queue = Queue()

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    def alloc_matrix(self):
        while True:
            addr = random.randrange(0, 2**16, 2*SIZE*SIZE)
            if addr not in self.addr_set:
                self.addr_set.add(addr)
                return addr

    def dealloc_matrix(self, addr):
        self.addr_set.remove(addr)

    async def axil_read(self, addr: int) -> int:
        return int.from_bytes((await self.axil.read(addr, 8)).data, 'little')

    async def axil_write(self, addr: int, val: int):
        await self.axil.write(addr, val.to_bytes(8, 'little'))

    async def send_a(self, a, a_addr, c_addr):
        a = [syst_gen.pack_fp16_vector(vector) for vector in a]

        self.axi_ram.write(a_addr, bytearray(elem for row in a for elem in int(row, 16).to_bytes(2*SIZE, 'little')))
        self.axi_ram.write(c_addr, b"DEADBEEF"*4)

        await self.axil_write(A_ADDR_REG, a_addr)
        await self.axil_write(C_ADDR_REG, c_addr)

        while True:
            if ((await self.axil_read(CTRL_REG)) & 1) == 1:
                await self.axil_write(CTRL_REG, 1 << 8)
                break

    async def send_b(self, b, b_addr):
        b = [syst_gen.pack_fp16_vector(vector) for vector in b.T]

        self.axi_ram.write(b_addr, bytearray(elem for col in b for elem in int(col, 16).to_bytes(2*SIZE, 'little')))

        await self.axil_write(B_ADDR_REG, b_addr)

        while True:
            if (((await self.axil_read(CTRL_REG)) >> 16) & 1) == 1:
                await self.axil_write(CTRL_REG, 1 << 24)
                break

    async def recieve_c(self, c_addr):
        c = np.zeros((SIZE, SIZE), dtype=np.float16)

        c_bytes = self.axi_ram.read(c_addr, 2*SIZE*SIZE)
        for i in range(SIZE):
            vector = []
            val = int.from_bytes(c_bytes[i*2*SIZE:(i+1)*2*SIZE], 'little')
            for _ in range(SIZE):
                vector.append(np.uint16(val & 0xFFFF).view(np.float16))
                val = val >> 16

            for j in range(SIZE):
                c[i, j] = vector[-j-1]
        return c

    async def sender(self):
        rng = np.random.default_rng(SEED)
        b = None
        b_addr = None
        for i in range(NR_ITERS):
            if b is None:
                b = rng.uniform(-2.0, 2.0, (SIZE, SIZE)).astype(np.float16)
                b_addr = self.alloc_matrix()
                await self.send_b(b, b_addr)

            a = rng.uniform(-2.0, 2.0, (SIZE, SIZE)).astype(np.float16)
            a_addr = self.alloc_matrix()
            c_addr = self.alloc_matrix()
            await self.send_a(a, a_addr, c_addr)

            c = syst_gen.multiply_fp16_accumulate(a, b)

            await self.queue.put((i, (a_addr, a), (b_addr, b), (c_addr, c)))

            if random.randint(0, 999) < B_RENEW_PROBABILITY*1000:
                b = None

    async def reciever(self):
        last_b_addr = None
        i = 0
        while i != NR_ITERS:
            need_to_read = 0
            while True:
                c_count = await self.axil_read(C_CNT_REG)
                if i != c_count:
                    need_to_read = c_count - i
                    break

            for _ in range(need_to_read):
                ans_i, ans_a, ans_b, ans_c = await self.queue.get()

                c = await self.recieve_c(ans_c[0])

                assert np.array_equal(c, ans_c[1])
                assert i == ans_i
                i += 1

                self.dealloc_matrix(ans_a[0])
                self.dealloc_matrix(ans_c[0])
                if last_b_addr != ans_b[0]:
                    if not last_b_addr is None:
                        self.dealloc_matrix(last_b_addr)
                    last_b_addr = ans_b[0]

    def set_sender_pause_gen(self):
        self.axil.read_if.ar_channel.set_pause_generator(gen_rand_bit())
        self.axil.read_if.r_channel.set_pause_generator(gen_rand_bit())
        self.axil.write_if.aw_channel.set_pause_generator(gen_rand_bit())
        self.axil.write_if.w_channel.set_pause_generator(gen_rand_bit())
        self.axil.write_if.b_channel.set_pause_generator(gen_rand_bit())

    async def test(self):
        sender = cocotb.start_soon(self.sender())
        reciever = cocotb.start_soon(self.reciever())

        await Combine(sender, reciever)

        await Timer(1000, 'ns')

        assert (await self.axil_read(C_CNT_REG)) == NR_ITERS


@cocotb.test()
async def simple_test(dut):
    tb = TB(dut)

    await tb.reset()

    await tb.test()

@cocotb.test()
async def ctrl_idle_test(dut):
    tb = TB(dut)
    tb.set_sender_pause_gen()

    await tb.reset()

    await tb.test()

@cocotb.test()
async def backpressure_test(dut):
    tb = TB(dut)
    tb.axi_ram.write_if.aw_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.w_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.b_channel.set_pause_generator(gen_rand_bit())

    await tb.reset()

    await tb.test()

@cocotb.test()
async def idle_test(dut):
    tb = TB(dut)
    tb.axi_ram.read_if.ar_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.read_if.r_channel.set_pause_generator(gen_rand_bit())

    await tb.reset()

    await tb.test()

@cocotb.test()
async def stress_test(dut):
    tb = TB(dut)
    tb.set_sender_pause_gen()
    tb.axi_ram.write_if.aw_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.w_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.b_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.read_if.ar_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.read_if.r_channel.set_pause_generator(gen_rand_bit())

    await tb.reset()

    await tb.test()

