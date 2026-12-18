global count_buffer

section .text

; count_buffer: add the lines, words, and bytes of a buffer to running totals.
;   Specification: count_buffer.md. Interface: counts.h.
;   in:  rdi = address of struct counts (lines, words, bytes, in_word at
;        offsets 0, 8, 16, 24), rsi = buffer, rdx = length
;   Reads only buffer[0] to buffer[length - 1] and the structure.
;   Changes: rax, rsi, r8, r9, r10, r11. Uses no stack.
count_buffer:
    mov r8, [rdi]               ; r8  = lines
    mov r9, [rdi + 8]           ; r9  = words
    mov r10, [rdi + 24]         ; r10 = in_word, 0 or 1
    add [rdi + 16], rdx         ; bytes += length
    lea r11, [rsi + rdx]        ; r11 = end of the buffer

.next_byte:
    cmp rsi, r11
    jae .done                   ; no bytes left, also when length is 0
    movzx eax, byte [rsi]
    inc rsi

    cmp eax, 10
    jne .not_newline
    inc r8                      ; a newline ends a line
.not_newline:
    cmp eax, ' '
    je .whitespace
    sub eax, 9                  ; tab to carriage return (9 to 13)
    cmp eax, 4                  ; become 0 to 4; all others are larger
    jbe .whitespace

    test r10, r10               ; a word byte
    jnz .next_byte              ; inside a word already
    mov r10d, 1
    inc r9                      ; a new word starts here
    jmp .next_byte

.whitespace:
    xor r10d, r10d
    jmp .next_byte

.done:
    mov [rdi], r8
    mov [rdi + 8], r9
    mov [rdi + 24], r10
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
