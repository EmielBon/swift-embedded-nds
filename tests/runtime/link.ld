ENTRY(_start)
SECTIONS {
	. = 0x0;
	.vectors : { KEEP(*(.vectors)) }
	. = 0x10000;
	.text : { *(.text*) *(.rodata*) *(.ARM.*) }
	.data : { *(.data*) *(.got*) }
	.bss : { *(.bss*) *(COMMON) }
	. = ALIGN(8);
	__heap_start = .;
	. = 0x01000000;
	__heap_end = .;
	. = 0x01010000;
	__exc_stack_top = .;
	. = 0x01100000;
	__stack_top = .;
}
