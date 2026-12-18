default rel
global main
extern printf
section .rodata
format: db "%.1f", 10, 0
half:   dq 0.5
section .text
main:
    sub rsp, 8                  ; aligned: entry rsp is 8 past a multiple of 16
    lea rdi, [format]
    movsd xmm0, [half]
    mov eax, 1                  ; one vector register holds an argument
    call printf wrt ..plt
    xor eax, eax
    add rsp, 8
    ret
section .note.GNU-stack noalloc noexec nowrite progbits
