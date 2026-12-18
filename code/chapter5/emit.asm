SYS_WRITE equ 1
SYS_EXIT  equ 60

STDOUT equ 1
STDERR equ 2

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

section .rodata
message:
    times 256 db "0123456789", 10
message_len: equ $ - message

error_text: db "emit: cannot write to standard output", 10
error_len:  equ $ - error_text

section .text
_start:
    lea rbx, [rel message]      ; address of the next byte to write
    mov r12, message_len        ; number of bytes still to write

.write_more:
    mov eax, SYS_WRITE
    mov edi, STDOUT
    mov rsi, rbx
    mov rdx, r12
    syscall

    test rax, rax
    js .write_failed            ; negative: the call failed
    jz .write_failed            ; zero: no progress, stop rather than loop

    add rbx, rax                ; skip the bytes already written
    sub r12, rax
    jnz .write_more             ; some bytes remain

    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov eax, SYS_WRITE          ; report the failure; the result is
    mov edi, STDERR             ; ignored because there is nowhere
    lea rsi, [rel error_text]   ; else to report a failure of this
    mov edx, error_len          ; write
    syscall

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
