%include "linux.inc"

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1
EXIT_BAD_ARGUMENT equ 2
EXIT_OUT_OF_RANGE equ 3

global _start

extern parse_i64
extern print_i64
extern string_length
extern write_all

section .rodata
invalid_text:  db "sum: not a valid integer: "
invalid_len:   equ $ - invalid_text
newline:       db 10
range_text:    db "sum: result out of range", 10
range_len:     equ $ - range_text
output_text:   db "sum: cannot write to standard output", 10
output_len:    equ $ - output_text

section .text
; At entry: [rsp] = argc, [rsp + 8] = argv[0], ..., [rsp + 8*argc] = 0.
_start:
    mov rbx, rsp                ; rbx = address of argc
    mov r13, [rbx]              ; r13 = argc
    mov r12d, 1                 ; r12 = index of the next argument
    xor r14d, r14d              ; r14 = sum so far
    sub rsp, 16                 ; [rsp] receives each parsed value;
                                ; rsp stays a multiple of 16

.next_argument:
    cmp r12, r13
    jae .print_sum
    mov r15, [rbx + 8*r12 + 8]  ; r15 = argv[r12]
    mov rdi, r15
    mov rsi, rsp
    call parse_i64
    test eax, eax
    jnz .bad_argument
    add r14, [rsp]
    jo .out_of_range
    inc r12
    jmp .next_argument

.print_sum:
    mov edi, STDOUT
    mov rsi, r14
    call print_i64
    test rax, rax
    jnz .output_error
    mov edi, EXIT_OK
    jmp .exit

.bad_argument:
    mov edi, STDERR
    lea rsi, [rel invalid_text]
    mov edx, invalid_len
    call write_all
    mov rdi, r15
    call string_length
    mov edi, STDERR
    mov rsi, r15
    mov rdx, rax
    call write_all
    mov edi, STDERR
    lea rsi, [rel newline]
    mov edx, 1
    call write_all
    mov edi, EXIT_BAD_ARGUMENT
    jmp .exit

.out_of_range:
    mov edi, STDERR
    lea rsi, [rel range_text]
    mov edx, range_len
    call write_all
    mov edi, EXIT_OUT_OF_RANGE
    jmp .exit

.output_error:
    mov edi, STDERR
    lea rsi, [rel output_text]
    mov edx, output_len
    call write_all
    mov edi, EXIT_OUTPUT_ERROR

.exit:
    mov eax, SYS_EXIT
    syscall
