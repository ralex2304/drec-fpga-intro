import logging
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
from cocotbext.axi import AxiStreamBus, AxiStreamSink, AxiStreamSource
import random

NR_ITERS = 10000

TDATA_WIDTH = 64

def gen_rand_bit(rate=1.0):
    while True:
        yield int(random.randint(0, 1000-1) < rate*1000/2)

class TB:
    def __init__(self, dut):
        self.dut = dut

        logging.getLogger("cocotb.axis_fifo.s").setLevel(logging.WARN)
        self.axis_source = AxiStreamSource(
                AxiStreamBus.from_prefix(self.dut, "s"),
                self.dut.aclk,
                self.dut.areset_n,
                reset_active_level=False,
        )

        logging.getLogger("cocotb.axis_fifo.m").setLevel(logging.WARN)
        self.axis_sink = AxiStreamSink(
                AxiStreamBus.from_prefix(self.dut, "m"),
                self.dut.aclk,
                self.dut.areset_n,
                reset_active_level=False,
        )

        clock = Clock(dut.aclk, 1, unit="ns").start(start_high=False)
        cocotb.start_soon(clock)

    async def reset(self):
        self.dut.areset_n.value = 0
        await RisingEdge(self.dut.aclk)
        self.dut.areset_n.value = 1;
        await RisingEdge(self.dut.aclk)

    async def test(self):
        data = []
        for _ in range(NR_ITERS):
            d = random.randrange(0, 2**TDATA_WIDTH-1)
            data.append(d)
            await self.axis_source.send(d.to_bytes((TDATA_WIDTH+7)//8, 'little'))

        for d in data:
            r = int.from_bytes((await self.axis_sink.recv()).tdata, 'little')
            assert d == r

@cocotb.test()
async def fifo_test(dut):
    tb = TB(dut)

    await tb.reset()

    await tb.test()

@cocotb.test()
async def backpressure_test(dut):
    tb = TB(dut)
    tb.axis_source.set_pause_generator(gen_rand_bit())
    tb.axis_sink.set_pause_generator(gen_rand_bit(0.75))

    await tb.reset()

    await tb.test()

@cocotb.test()
async def idle_test(dut):
    tb = TB(dut)
    tb.axis_source.set_pause_generator(gen_rand_bit(0.75))
    tb.axis_sink.set_pause_generator(gen_rand_bit())

    await tb.reset()

    await tb.test()

@cocotb.test()
async def stress_test(dut):
    tb = TB(dut)
    tb.axis_source.set_pause_generator(gen_rand_bit())
    tb.axis_sink.set_pause_generator(gen_rand_bit())

    await tb.reset()

    await tb.test()

