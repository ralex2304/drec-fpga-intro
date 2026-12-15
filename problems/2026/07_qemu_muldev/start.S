.syntax unified
.arm
.section .text.boot, "ax"
.global boot
boot:
    ldr sp, =0x40010000
    bl _start
1:
    wfi
    b 1b
