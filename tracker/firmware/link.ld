ENTRY(_start)
MEMORY { ram (rwx) : ORIGIN = 0, LENGTH = 8K }
PHDRS { image PT_LOAD FLAGS(7); }
SECTIONS {
    .text : { *(.text.start) *(.text*) } > ram :image
    .rodata : { *(.rodata*) *(.srodata*) } > ram :image
    .data : { *(.data*) *(.sdata*) } > ram :image
    . = ALIGN(4);
    __bss_start = .;
    .bss : { *(.bss*) *(.sbss*) *(COMMON) } > ram :image
    . = ALIGN(4);
    __bss_end = .;
    ASSERT(__bss_end <= 0x1800, "Firmware leaves less than 2 KiB for the stack")
}
