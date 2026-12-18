default rel                     ; [label] means [rel label] in this file

global main

extern printf
extern strlen

section .rodata
format: db "%d %zu %s", 10, 0

section .text
; int main(int argc, char **argv)
main:
    push rbx                    ; three callee-saved registers; with
    push r12                    ; the return address that makes 32 bytes,
    push r13                    ; so rsp is a multiple of 16 again

    mov ebx, edi                ; rbx = argc
    mov r12, rsi                ; r12 = argv
    xor r13d, r13d              ; r13 = index

.next:
    cmp r13, rbx
    jae .done
    mov rdi, [r12 + 8*r13]
    call strlen wrt ..plt       ; rax = length of argv[r13]

    lea rdi, [format]
    mov esi, r13d
    mov rdx, rax
    mov rcx, [r12 + 8*r13]
    xor eax, eax                ; variadic call: no vector registers used
    call printf wrt ..plt

    inc r13
    jmp .next

.done:
    xor eax, eax                ; return 0
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
