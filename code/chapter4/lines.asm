SYS_WRITE equ 1
SYS_EXIT  equ 60

global _start

section .rodata
line:     db "line", 10
line_len: equ $ - line

section .text
_start:
    mov ebx, 3                  ; number of lines to write

.next:
    mov eax, SYS_WRITE
    mov edi, 1
    lea rsi, [rel line]
    mov edx, line_len
    syscall

    dec ebx
    jnz .next

    mov eax, SYS_EXIT
    xor edi, edi
    syscall
