default rel

global count_buffer_checked

extern count_buffer

; Values placed in the callee-saved registers before the call.
CANARY_RBX equ 0x1b1b1b1b1b1b1b1b
CANARY_RBP equ 0x2b2b2b2b2b2b2b2b
CANARY_R12 equ 0x3c3c3c3c3c3c3c3c
CANARY_R13 equ 0x4d4d4d4d4d4d4d4d
CANARY_R14 equ 0x5e5e5e5e5e5e5e5e
CANARY_R15 equ 0x6f6f6f6f6f6f6f6f

DIRECTION_FLAG equ 0x400

%macro expect 3                 ; expect REGISTER, VALUE, BIT
    mov rcx, %2
    cmp %1, rcx
    je %%kept
    or eax, %3
%%kept:
%endmacro

section .bss
saved_rsp: resq 1

section .text

; count_buffer_checked: call count_buffer and check the ABI promises it makes.
;   in:  the arguments of count_buffer, unchanged
;   out: eax = 0 if count_buffer preserved rbx, rbp, r12 to r15, and rsp and
;        returned with the direction flag clear; otherwise a bit mask:
;        1 rbx, 2 rbp, 4 r12, 8 r13, 16 r14, 32 r15, 64 rsp, 128 direction
count_buffer_checked:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8                  ; return address + 6 pushes + 8 = 64 bytes
    mov [saved_rsp], rsp

    mov rbx, CANARY_RBX
    mov rbp, CANARY_RBP
    mov r12, CANARY_R12
    mov r13, CANARY_R13
    mov r14, CANARY_R14
    mov r15, CANARY_R15
    call count_buffer

    xor eax, eax
    expect rbx, CANARY_RBX, 1
    expect rbp, CANARY_RBP, 2
    expect r12, CANARY_R12, 4
    expect r13, CANARY_R13, 8
    expect r14, CANARY_R14, 16
    expect r15, CANARY_R15, 32
    cmp rsp, [saved_rsp]
    je .rsp_kept
    or eax, 64
    mov rsp, [saved_rsp]        ; recover, so the pops below still work
.rsp_kept:
    pushfq
    pop rcx
    test ecx, DIRECTION_FLAG
    jz .direction_clear
    or eax, 128
    cld
.direction_clear:

    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
