%include "linux.inc"

global write_all

section .text

; write_all: write a whole buffer to a file descriptor.
;   in:  edi = file descriptor, rsi = buffer address, rdx = length
;   out: rax = 0 on success, or a negative error number
;   A write that makes no progress is reported as -EIO.
;   Changes: rax, rcx, rdx, rsi, r11. Uses no stack beyond the return address.
write_all:
.again:
    test rdx, rdx
    jz .success                 ; nothing (left) to write
    mov eax, SYS_WRITE
    syscall                     ; keeps rdi, rsi, rdx; changes rcx, r11
    test rax, rax
    js .done                    ; negative: return the error number
    jz .no_progress
    add rsi, rax
    sub rdx, rax
    jmp .again

.success:
    xor eax, eax
    ret

.no_progress:
    mov rax, -EIO
.done:
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
