global _start
extern expected

section .bss
result: resq 1

section .text
_start:
    mov rax, 17
    mov rbx, 25
    add rax, rbx
    mov [rel result], rax

    mov rcx, [rel expected]
    cmp [rel result], rcx
    jne .failed

    push rax
    xor eax, eax
    pop rax

    cmp rax, rcx
    jne .failed

    mov eax, 60
    xor edi, edi
    syscall

.failed:
    mov eax, 60
    mov edi, 1
    syscall
