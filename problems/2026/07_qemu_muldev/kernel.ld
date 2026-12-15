ENTRY(boot)
SECTIONS
{
    . = 0x40010000;
    .text : { KEEP(*(.text.boot)) *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .data : { *(.data .data.*) }
    /DISCARD/ : { *(.ARM.exidx*) *(.ARM.extab*) }
}
