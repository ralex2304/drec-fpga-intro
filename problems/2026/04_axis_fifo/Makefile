SIM ?= icarus
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += $(PWD)/axis_fifo.sv $(PWD)/../../2025/02_fifo/fifo.v

TOPLEVEL = axis_fifo

MODULE = axis_fifo_tb

include $(shell cocotb-config --makefiles)/Makefile.sim
