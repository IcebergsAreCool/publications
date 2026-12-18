global format_i64
global print_i64

extern write_all

section .text

; format_i64: format a signed integer as decimal text.
;   in:  rdi = value, rsi = address just past the end of the output area,
;        which must have at least 20 bytes before it
;   out: rax = address of the first character; the text ends at rsi
;   Changes: rax, rcx, rdx, r8. Uses no stack beyond the return address.
format_i64:
    mov rax, rdi
    mov r8, rsi                 ; r8 = position of the next digit
    test rax, rax
    jns .convert
    neg rax                     ; unsigned magnitude, also for INT64_MIN

.convert:
    mov ecx, 10
.next_digit:
    xor edx, edx
    div rcx
    add dl, '0'
    dec r8
    mov [r8], dl
    test rax, rax
    jnz .next_digit

    test rdi, rdi
    jns .done
    dec r8
    mov byte [r8], '-'
.done:
    mov rax, r8
    ret

; print_i64: write a signed integer and a newline to a file descriptor.
;   in:  edi = file descriptor, rsi = value
;   out: rax = 0 on success, or a negative error number (see write_all)
;   Changes: the caller-saved registers. Uses 48 bytes of stack.
print_i64:
    push rbx                    ; rbx is callee-saved; this also aligns rsp
    sub rsp, 32                 ; local buffer at [rsp] to [rsp + 31]
    mov ebx, edi                ; keep the descriptor across the call

    mov byte [rsp + 31], 10     ; newline in the last byte
    mov rdi, rsi
    lea rsi, [rsp + 31]         ; digits end just before the newline
    call format_i64

    mov edi, ebx
    mov rsi, rax                ; first character
    lea rdx, [rsp + 32]
    sub rdx, rax                ; length, including the newline
    call write_all

    add rsp, 32
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
