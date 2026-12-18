global _start

section .rodata
message:     db "Hello, world!", 10
message_len: equ $ - message

section .text
_start:
    mov eax, 1                  ; Linux x86-64: write
    mov edi, 1                  ; file descriptor: standard output
    lea rsi, [rel message]      ; address of the bytes to write
    mov edx, message_len        ; number of bytes
    syscall

    mov eax, 60                 ; Linux x86-64: exit
    xor edi, edi                ; status: zero
    syscall