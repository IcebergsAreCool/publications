%include "linux.inc"

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

extern print_i64
extern write_all

section .rodata
values:
    dq 0, 7, -7, 10, 1000000007, -1
    dq 9223372036854775807, -9223372036854775808
values_end:

error_text: db "numbers: cannot write to standard output", 10
error_len:  equ $ - error_text

section .text
_start:
    lea r12, [rel values]       ; r12 is callee-saved: survives the calls

.next_value:
    lea rax, [rel values_end]
    cmp r12, rax
    jae .done

    mov edi, STDOUT
    mov rsi, [r12]
    call print_i64
    test rax, rax
    jnz .write_failed

    add r12, 8
    jmp .next_value

.done:
    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov edi, STDERR
    lea rsi, [rel error_text]
    mov edx, error_len
    call write_all              ; result ignored: nowhere else to report

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
