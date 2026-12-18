global count_buffer

section .text

; count_buffer: fast line, word, and byte counter.
count_buffer:
    mov rcx, rdx                ; bytes remaining
    add [rdi + 16], rdx         ; bytes += length
    mov rbx, [rdi + 24]         ; in_word
.loop:
    lodsb                       ; al = next byte
    cmp al, 10
    jne .check_space
    inc qword [rdi]             ; lines++
.check_space:
    cmp al, ' '
    jbe .space
    test rbx, rbx
    jnz .next
    inc qword [rdi + 8]         ; words++
    mov ebx, 1
    jmp .next
.space:
    xor ebx, ebx
.next:
    dec rcx
    jg .loop
    mov [rdi + 24], rbx
    ret
