	.section .vectors, "ax"
	.arm
	b _start            @ reset
	b undef_handler     @ undefined instruction (Swift trap)
	b .                 @ svc
	b abort_handler     @ prefetch abort
	b abort_handler     @ data abort
	b .
	b .
	b .

	.text
	.arm
	.global _start
	.type _start, %function
_start:
	ldr sp, =__stack_top
	bl main
	mov r0, #0
	bl semi_exit

	.type undef_handler, %function
undef_handler:
	ldr sp, =__exc_stack_top
	mov r0, lr
	mov r1, #1
	bl trap_report
	b semi_exit
	.type abort_handler, %function
abort_handler:
	ldr sp, =__exc_stack_top
	mov r0, lr
	mov r1, #2
	bl trap_report
	b semi_exit

	.global semi_writec
	.type semi_writec, %function
semi_writec:            @ r0 = pointer to the character
	mov r1, r0
	mov r0, #3
	svc 0x123456
	bx lr

	.global semi_exit
	.type semi_exit, %function
semi_exit:
	mov r0, #0x18
	ldr r1, =0x20026
	svc 0x123456
	b .
