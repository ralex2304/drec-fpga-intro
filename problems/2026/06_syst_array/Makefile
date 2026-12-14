SIM ?= modelsim
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += \
	src/sa_axi_top.sv \
	src/sa_axil_slave.sv \
	../05_syst_array/src/sa_axi_master.sv \
	../03_syst_array/src/sa_flow_ctrl.sv \
	../02_syst_array/src/pe.sv \
	../02_syst_array/src/sr.sv \
	../02_syst_array/src/sa_core.sv \
	../02_syst_array/src/sa_top.sv \
	../../2025/01_fp16/fp16add.v \
	../../2025/01_fp16/fp16mul.v \
	../../2025/02_fifo/fifo.v \

TOPLEVEL = sa_axi_top

MODULE = sa_axi_tb

include $(shell cocotb-config --makefiles)/Makefile.sim

