global string_length
global parse_i64

section .text

; string_length: count the bytes before the terminating zero byte.
;   in:  rdi = address of a zero-terminated string
;   out: rax = length
;   Changes: rax. Uses no stack beyond the return address.
string_length:
    xor eax, eax
.next:
    cmp byte [rdi + rax], 0
    je .done
    inc rax
    jmp .next
.done:
    ret

; parse_i64: parse a zero-terminated decimal integer.
;   Accepted: an optional '-' followed by one or more digits '0' to '9',
;   with a value from -9223372036854775808 to 9223372036854775807.
;   in:  rdi = address of the string, rsi = address of a 64-bit result
;   out: eax = 0 and the value stored at [rsi], or eax = 1 if the string
;        is not accepted, with [rsi] unchanged
;   Changes: rax, rcx, rdi, r8. Uses no stack beyond the return address.
parse_i64:
    xor eax, eax                ; value so far, kept zero or negative
    xor r8d, r8d                ; r8 = 1 if the number is negative
    cmp byte [rdi], '-'
    jne .first_digit
    mov r8d, 1
    inc rdi

.first_digit:
    cmp byte [rdi], 0
    je .invalid                 ; no digits at all

.next_digit:
    movzx ecx, byte [rdi]
    test ecx, ecx
    jz .end
    sub ecx, '0'
    cmp ecx, 9
    ja .invalid                 ; unsigned: bytes below '0' wrap to large
    imul rax, rax, 10
    jo .invalid
    sub rax, rcx                ; accumulate negatively: -9223372036854775808
    jo .invalid                 ; is reachable, +9223372036854775808 is not
    inc rdi
    jmp .next_digit

.end:
    test r8d, r8d
    jnz .store
    neg rax                     ; positive result
    jo .invalid                 ; the negation of INT64_MIN does not fit
.store:
    mov [rsi], rax
    xor eax, eax
    ret

.invalid:
    mov eax, 1
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
