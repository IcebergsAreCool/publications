global _start

section .text
_start:
    mov rax, -1
    mov rbx, 1
    cmp rax, rbx
    jl .signed_less             ; signed: -1 < 1
    mov edi, 1
    jmp .exit
.signed_less:
    cmp rax, rbx
    jb .unsigned_less           ; unsigned: 0xffff...ffff < 1 is false
    mov edi, 0
    jmp .exit
.unsigned_less:
    mov edi, 2
.exit:
    mov eax, 60
    syscall
