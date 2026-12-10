SIM ?= modelsim
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += \
	../03_syst_array/src/sa_flow_ctrl.sv \
	../02_syst_array/src/pe.sv \
	../02_syst_array/src/sr.sv \
	../02_syst_array/src/sa_core.sv \
	../02_syst_array/src/sa_top.sv \
	../../2025/01_fp16/fp16add.v \
	../../2025/01_fp16/fp16mul.v \
	../../2025/02_fifo/fifo.v \

TOPLEVEL = sa_flow_ctrl

MODULE = sa_flow_ctrl_tb

include $(shell cocotb-config --makefiles)/Makefile.sim

