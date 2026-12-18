SYS_WRITE equ 1
SYS_EXIT  equ 60

global _start

section .rodata
message:     db "Hello, world!", 10
message_len: equ $ - message

section .text
_start:
    mov eax, SYS_WRITE
    mov edi, 1                  ; standard output
    lea rsi, [rel message]
    mov edx, message_len
    syscall

    test rax, rax               ; negative result: the call failed
    js .failed

    mov eax, SYS_EXIT
    xor edi, edi
    syscall

.failed:
    neg rax                     ; -9 becomes 9
    mov edi, eax                ; exit status: the error number
    mov eax, SYS_EXIT
    syscall
