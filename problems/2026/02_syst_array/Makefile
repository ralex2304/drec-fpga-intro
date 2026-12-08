TOP_TB_NAME := sa_tb

TB_LIST := tb/sa_tb.sv

RTL_LIST :=  \
	src/pe.sv \
	src/sr.sv \
	src/sa_core.sv \
	src/sa_top.sv \
	../../2025/01_fp16/fp16add.v \
	../../2025/01_fp16/fp16mul.v \

VCD_FILE := dump.vcd

NUM_TESTS ?= 200
B_SKIP_RATIO ?= 2

DEFINES := +define+NUM_TESTS=$(NUM_TESTS) +define+B_SKIP_RATIO=$(B_SKIP_RATIO)

MATRICES := a.mem b.mem c.mem

ifeq ($(GUI), 1)
VSIM_FLAGS :=
else
VSIM_FLAGS := -c -do 'vcd file $(VCD_FILE); vcd add -r /$(TOP_TB_NAME)/*; run -all'
endif

vsim: $(TB_LIST) $(RTL_LIST) gen_matrices
	vlog $(TB_LIST) $(RTL_LIST) $(DEFINES)
	vsim work.$(TOP_TB_NAME) $(VSIM_FLAGS) $(VSIM_LIBS)

verilator: $(TB_LIST) $(RTL_LIST) gen_matrices
	verilator --binary -Wno-fatal $(DEFINES) $(TB_LIST) $(RTL_LIST)
	./obj_dir/V$(TOP_TB_NAME)

lint: $(RTL_LIST) 
	verilator --lint-only $^

clean:
	rm -rf transcript work obj_dir

waves: $(VCD_FILE)
	gtkwave $(VCD_FILE) &

gen_matrices:
	python3 tb/fp16_systolic_gen.py -n $(NUM_TESTS) -r $(B_SKIP_RATIO)

.PHONY: clean verilator waves vsim gen_matrices
