; wcount: count lines, words, and bytes in files or standard input.
; Specification: wcount.md.

%include "linux.inc"

EXIT_OK           equ 0
EXIT_FILE_ERROR   equ 1
EXIT_OUTPUT_ERROR equ 2

READ_SIZE   equ 65536
COUNTS_SIZE equ 32              ; struct counts: lines, words, bytes, in_word

global _start

extern count_buffer
extern format_i64
extern string_length
extern write_all

section .rodata
prefix:        db "wcount: "
prefix_len:    equ $ - prefix
cannot_open:   db ": cannot open", 10
open_len:      equ $ - cannot_open
cannot_read:   db ": cannot read", 10
read_len:      equ $ - cannot_read
output_text:   db "wcount: cannot write to standard output", 10
output_len:    equ $ - output_text
stdin_name:    db "standard input", 0
total_name:    db "total", 0
space:         db " "
newline:       db 10

section .bss
read_buffer:   resb READ_SIZE

section .text

; count_file: read a file descriptor to its end, adding to a struct counts.
;   in:  edi = file descriptor, rsi = address of struct counts
;   out: rax = 0 at end of file, or a negative error number from read
;   Changes: the caller-saved registers. Uses 32 bytes of stack.
count_file:
    push rbx
    push r12
    push r13                    ; with the return address: 32 bytes
    mov ebx, edi                ; rbx = descriptor
    mov r12, rsi                ; r12 = counts

.read_more:
    mov eax, SYS_READ
    mov edi, ebx
    lea rsi, [rel read_buffer]
    mov edx, READ_SIZE
    syscall
    test rax, rax
    jz .done                    ; 0: end of file
    js .done                    ; negative: return the error
    mov rdi, r12
    lea rsi, [rel read_buffer]
    mov rdx, rax                ; count only the bytes read
    call count_buffer
    jmp .read_more

.done:
    pop r13
    pop r12
    pop rbx
    ret

; write_counts: write "lines words bytes" and, if a name is given,
; a space and the name, then a newline, to standard output.
;   in:  rdi = address of struct counts, rsi = zero-terminated name or 0
;   out: rax = 0 on success, or a negative error number
;   Changes: the caller-saved registers. Uses 96 bytes of stack.
write_counts:
    push rbx
    push r12
    push r13
    sub rsp, 64                 ; text buffer at [rsp] to [rsp + 63]
    mov rbx, rdi                ; rbx = counts
    mov r12, rsi                ; r12 = name or 0

    mov rdi, [rbx + 16]         ; bytes, rightmost
    lea rsi, [rsp + 64]
    call format_i64
    dec rax
    mov byte [rax], ' '
    mov rdi, [rbx + 8]          ; words
    mov rsi, rax
    call format_i64
    dec rax
    mov byte [rax], ' '
    mov rdi, [rbx]              ; lines, leftmost
    mov rsi, rax
    call format_i64             ; at most 3 * 20 + 2 = 62 bytes used

    mov edi, STDOUT
    mov rsi, rax
    lea rdx, [rsp + 64]
    sub rdx, rax
    call write_all
    test rax, rax
    jnz .done

    test r12, r12
    jz .end_line
    mov edi, STDOUT
    lea rsi, [rel space]
    mov edx, 1
    call write_all
    test rax, rax
    jnz .done
    mov rdi, r12
    call string_length
    mov edi, STDOUT
    mov rsi, r12
    mov rdx, rax
    call write_all
    test rax, rax
    jnz .done

.end_line:
    mov edi, STDOUT
    lea rsi, [rel newline]
    mov edx, 1
    call write_all

.done:
    add rsp, 64
    pop r13
    pop r12
    pop rbx
    ret

; report: write "wcount: NAME: MESSAGE" to standard error.
;   in:  rdi = zero-terminated name, rsi = message (": ..." and newline),
;        rdx = message length
;   out: nothing; failures are ignored, as there is nowhere to report them
;   Changes: the caller-saved registers. Uses 32 bytes of stack.
report:
    push rbx
    push r12
    push r13
    mov rbx, rdi                ; rbx = name
    mov r12, rsi                ; r12 = message
    mov r13, rdx                ; r13 = message length

    mov edi, STDERR
    lea rsi, [rel prefix]
    mov edx, prefix_len
    call write_all
    mov rdi, rbx
    call string_length
    mov edi, STDERR
    mov rsi, rbx
    mov rdx, rax
    call write_all
    mov edi, STDERR
    mov rsi, r12
    mov rdx, r13
    call write_all

    pop r13
    pop r12
    pop rbx
    ret

; Program entry. Registers that live across calls:
;   rbx = address of argc   r12 = index of the next argument
;   r13 = argc              r14 = current name     r15 = exit status
;   rbp = current file descriptor
; Stack: [rsp] = counts for one file, [rsp + 32] = total counts.
_start:
    mov rbx, rsp
    mov r13, [rbx]
    xor r15d, r15d              ; status so far: success
    sub rsp, 2 * COUNTS_SIZE    ; rsp stays a multiple of 16
    xor eax, eax
    mov ecx, 8
.zero_counts:
    mov [rsp + 8*rcx - 8], rax  ; clear both structures, 8 bytes at a time
    dec ecx
    jnz .zero_counts

    cmp r13, 1
    ja .files

    ; No arguments: count standard input.
    mov edi, STDIN
    mov rsi, rsp
    call count_file
    test rax, rax
    jz .print_stdin
    lea rdi, [rel stdin_name]
    lea rsi, [rel cannot_read]
    mov edx, read_len
    call report
    mov r15d, EXIT_FILE_ERROR
    jmp .exit
.print_stdin:
    mov rdi, rsp
    xor esi, esi                ; no name
    call write_counts
    test rax, rax
    jnz .output_error
    jmp .exit

.files:
    mov r12d, 1
.next_file:
    cmp r12, r13
    jae .print_total
    mov r14, [rbx + 8*r12 + 8]  ; r14 = argv[r12]
    inc r12

    mov eax, SYS_OPEN
    mov rdi, r14
    mov esi, O_RDONLY
    xor edx, edx
    syscall
    test rax, rax
    jns .opened
    mov rdi, r14
    lea rsi, [rel cannot_open]
    mov edx, open_len
    call report
    mov r15d, EXIT_FILE_ERROR
    jmp .next_file

.opened:
    mov rbp, rax                ; rbp = descriptor
    xor eax, eax
    mov [rsp], rax              ; start this file's counts at zero
    mov [rsp + 8], rax
    mov [rsp + 16], rax
    mov [rsp + 24], rax
    mov edi, ebp
    mov rsi, rsp
    call count_file
    mov r8, rax                 ; keep the result across close
    mov eax, SYS_CLOSE
    mov edi, ebp
    syscall                     ; close changes rcx and r11, not r8
    test r8, r8
    jz .print_file
    mov rdi, r14
    lea rsi, [rel cannot_read]
    mov edx, read_len
    call report
    mov r15d, EXIT_FILE_ERROR
    jmp .next_file

.print_file:
    mov rdi, rsp
    mov rsi, r14
    call write_counts
    test rax, rax
    jnz .output_error
    mov rax, [rsp]              ; add this file to the total
    add [rsp + 32], rax
    mov rax, [rsp + 8]
    add [rsp + 40], rax
    mov rax, [rsp + 16]
    add [rsp + 48], rax
    jmp .next_file

.print_total:
    cmp r13, 2
    jbe .exit                   ; one file: no total line
    lea rdi, [rsp + 32]
    lea rsi, [rel total_name]
    call write_counts
    test rax, rax
    jnz .output_error
    jmp .exit

.output_error:
    mov edi, STDERR
    lea rsi, [rel output_text]
    mov edx, output_len
    call write_all
    mov r15d, EXIT_OUTPUT_ERROR

.exit:
    mov eax, SYS_EXIT
    mov edi, r15d
    syscall
