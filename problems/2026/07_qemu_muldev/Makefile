.PHONY: run
run: build
	./drec-fpga-intro-qemu/build/qemu-system-arm -M virt -cpu cortex-a15 -nographic -kernel mul-dev-check.bin

.PHONY: build
build:
	clang --target=arm-none-eabi -mcpu=cortex-a15 -marm \
	  -O2 -ffreestanding -fno-stack-protector -nostdlib -fuse-ld=lld \
	  -Wl,-T,"kernel.ld" "start.S" mul-dev-check.c \
	  -o "mul-dev-check.elf"
	llvm-objcopy -O binary "mul-dev-check.elf" mul-dev-check.bin
