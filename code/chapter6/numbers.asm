SYS_WRITE equ 1
SYS_EXIT  equ 60

STDOUT equ 1
STDERR equ 2

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

section .rodata
values:
    dq 0, 7, -7, 10, 1000000007, -1
    dq 9223372036854775807, -9223372036854775808
values_end:

error_text: db "numbers: cannot write to standard output", 10
error_len:  equ $ - error_text

section .bss
line:     resb 24               ; sign, up to 20 digits, newline
line_end:

section .text
_start:
    lea r12, [rel values]       ; address of the next value

.next_value:
    lea rax, [rel values_end]
    cmp r12, rax
    jae .done                   ; addresses are unsigned

    mov r13, [r12]              ; the value, kept for its sign
    mov rax, r13
    lea rbx, [rel line_end - 1]
    mov byte [rbx], 10          ; the line ends with a newline

    test rax, rax
    jns .convert
    neg rax                     ; magnitude of a negative value

.convert:
    mov ecx, 10
.next_digit:
    xor edx, edx                ; dividend is rdx:rax
    div rcx                     ; rax = quotient, rdx = remainder
    add dl, '0'
    dec rbx
    mov [rbx], dl               ; digits are produced right to left
    test rax, rax
    jnz .next_digit

    test r13, r13
    jns .write
    dec rbx
    mov byte [rbx], '-'

.write:
    lea r14, [rel line_end]
    sub r14, rbx                ; number of bytes in the line
.write_more:
    mov eax, SYS_WRITE
    mov edi, STDOUT
    mov rsi, rbx
    mov rdx, r14
    syscall
    test rax, rax
    js .write_failed
    jz .write_failed
    add rbx, rax
    sub r14, rax
    jnz .write_more

    add r12, 8                  ; each value is eight bytes
    jmp .next_value

.done:
    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov eax, SYS_WRITE
    mov edi, STDERR
    lea rsi, [rel error_text]
    mov edx, error_len
    syscall

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
