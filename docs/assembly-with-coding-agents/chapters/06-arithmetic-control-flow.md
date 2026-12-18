# Chapter 6: Arithmetic, comparisons, and control flow

Chapter 5's program wrote text that was stored in the executable. Most
programs compute what they write. This chapter covers the instructions that
compute and decide: arithmetic, the flags it leaves behind, the conditional
jumps that read those flags, and the loops built from them. The running
example turns signed 64-bit integers into decimal text, a small task that
touches division, the difference between signed and unsigned values, and
the edge cases where agent-written code most often goes wrong.

## 6.1 Arithmetic sets flags

The basic integer instructions take a destination and a source, and store
the result in the destination:

| Instruction | Effect |
| --- | --- |
| `add a, b` | `a = a + b` |
| `sub a, b` | `a = a - b` |
| `inc a`, `dec a` | `a = a + 1`, `a = a - 1` |
| `neg a` | `a = 0 - a` |
| `imul a, b` | `a = a * b`, keeping the low bits |
| `cmp a, b` | computes `a - b` for its flags only |
| `test a, b` | computes `a AND b` for its flags only |

Besides the result, these instructions update four flags that conditional
jumps use:

| Flag | Set when |
| --- | --- |
| `ZF`, zero | the result is zero |
| `SF`, sign | the result's highest bit is 1 |
| `CF`, carry | an unsigned result did not fit: a carry out of, or a borrow into, the highest bit |
| `OF`, overflow | a signed result did not fit |

The details vary by instruction, and they matter when a jump depends on
them. `inc` and `dec` leave `CF` unchanged. `test` always clears `CF` and
`OF`. Two-operand `imul` sets `CF` and `OF` when the signed product did not
fit in the destination. `mov` and `lea` change no flags at all, which is why
Chapter 2 could place a `mov` between a comparison and its jump. When the
exact flag behavior of an instruction matters, check the instruction
reference in the Intel or AMD manual rather than an agent's summary.

## 6.2 Signed and unsigned are interpretations

A register holds 64 bits. Whether those bits mean a signed or an unsigned
number is decided by the instructions that use them, not by the register.
The bit pattern with all 64 bits set is 18446744073709551615 as an unsigned
number and −1 as a signed number in two's complement. `add` and `sub`
produce the same bits for both interpretations, and set both `CF` and `OF`,
so that later instructions can choose the interpretation they need.

The choice is made at the comparison. This program compares −1 with 1 twice,
once as signed numbers and once as unsigned numbers:

```nasm
global _start

section .text
_start:
    mov rax, -1
    mov rbx, 1
    cmp rax, rbx
    jl .signed_less             ; signed: -1 < 1
    mov edi, 1
    jmp .exit
.signed_less:
    cmp rax, rbx
    jb .unsigned_less           ; unsigned: 0xffff...ffff < 1 is false
    mov edi, 0
    jmp .exit
.unsigned_less:
    mov edi, 2
.exit:
    mov eax, 60
    syscall
```

It exits with status 0. `jl` (jump if less) treats the operands as signed
and takes the branch. `jb` (jump if below) treats the same bits as unsigned,
where the left operand is the largest possible value, and does not.

## 6.3 Choose the jump that matches the data

Each conditional jump tests a combination of flags. The names encode the
interpretation: *above* and *below* are unsigned; *greater* and *less* are
signed.

| After `cmp a, b`, jump if | Unsigned | Signed |
| --- | --- | --- |
| `a == b` | `je` | `je` |
| `a != b` | `jne` | `jne` |
| `a > b` | `ja` | `jg` |
| `a >= b` | `jae` | `jge` |
| `a < b` | `jb` | `jl` |
| `a <= b` | `jbe` | `jle` |

Other jumps test a single flag: `js` and `jns` for the sign, `jz` and `jnz`
for zero (the same instructions as `je` and `jne`), `jc` and `jnc` for
carry, and `jo` and `jno` for overflow.

Addresses, sizes, counts, and byte values are unsigned. Use `ja`, `jae`,
`jb`, and `jbe` for them. A signed jump on a size works for small values and
fails for large ones, so tests with small inputs will not reveal it. When an
agent writes a comparison, ask what the operands represent, then check that
the jump agrees.

## 6.4 Division uses a pair of registers

Division is the instruction most likely to surprise. `div rcx` divides the
128-bit unsigned number formed by `rdx` (high half) and `rax` (low half) by
`rcx`. It puts the quotient in `rax` and the remainder in `rdx`. `idiv`
does the same for signed numbers.

Because `rdx` is part of the dividend, it must be prepared before every
division. For unsigned division of a 64-bit value, clear it with
`xor edx, edx`. For signed division, `cqo` fills `rdx` with copies of the
sign bit of `rax`, which extends the signed value to 128 bits. If the
quotient does not fit in 64 bits, or the divisor is zero, the processor
raises a divide error, and Linux ends the program with `SIGFPE`. The shell
reports “Floating point exception” and status 136, 128 plus 8, even though
no floating point was involved.

Multiplication has a matching form. One-operand `mul rcx` multiplies `rax`
by `rcx` and puts the 128-bit product in `rdx:rax`; it changes `rdx` even
if the product is small. The two-operand `imul rax, rcx` keeps only the low
64 bits and changes no other register.

## 6.5 Loops are jumps

x86-64 has no loop statement. A loop is a conditional jump backward. Two
shapes cover most cases:

```nasm
; test at the bottom: the body runs at least once
.again:
    ; body
    test rax, rax
    jnz .again

; test at the top: the body may run zero times
.check:
    cmp rbx, r12
    jae .done
    ; body
    jmp .check
.done:
```

Choose the shape from the specification. Converting a number to decimal
must produce at least one digit, even for zero, so the test belongs at the
bottom. Walking through a table must handle an empty table, so the test
belongs at the top.

There is also a `loop` instruction, which decrements `rcx` and jumps if the
result is not zero. It ties the counter to `rcx`, which Chapter 4 showed is
destroyed by every `syscall`. Prefer an explicit `dec` and `jnz` on a
register you chose.

## 6.6 Turn a number into decimal text

To print a number, the program must produce its decimal digits. Dividing by
10 gives the last digit as the remainder; repeating with the quotient gives
the digits from right to left until the quotient is zero. Writing them into
a buffer from its end toward its start leaves them in the right order.

A negative number is written as a minus sign followed by the digits of its
magnitude. `neg` computes the magnitude, with one exception. The smallest
64-bit signed value, −9223372036854775808, has no positive counterpart in 64
signed bits; `neg` leaves its bit pattern unchanged. Read as an unsigned
number, though, that pattern is 9223372036854775808, which is exactly the
magnitude. The conversion therefore treats the magnitude as unsigned and
uses `div`, which makes the edge case correct without special code.

This program writes eight values, one per line:

```nasm
SYS_WRITE equ 1
SYS_EXIT  equ 60

STDOUT equ 1
STDERR equ 2

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

section .rodata
values:
    dq 0, 7, -7, 10, 1000000007, -1
    dq 9223372036854775807, -9223372036854775808
values_end:

error_text: db "numbers: cannot write to standard output", 10
error_len:  equ $ - error_text

section .bss
line:     resb 24               ; sign, up to 20 digits, newline
line_end:

section .text
_start:
    lea r12, [rel values]       ; address of the next value

.next_value:
    lea rax, [rel values_end]
    cmp r12, rax
    jae .done                   ; addresses are unsigned

    mov r13, [r12]              ; the value, kept for its sign
    mov rax, r13
    lea rbx, [rel line_end - 1]
    mov byte [rbx], 10          ; the line ends with a newline

    test rax, rax
    jns .convert
    neg rax                     ; magnitude of a negative value

.convert:
    mov ecx, 10
.next_digit:
    xor edx, edx                ; dividend is rdx:rax
    div rcx                     ; rax = quotient, rdx = remainder
    add dl, '0'
    dec rbx
    mov [rbx], dl               ; digits are produced right to left
    test rax, rax
    jnz .next_digit

    test r13, r13
    jns .write
    dec rbx
    mov byte [rbx], '-'

.write:
    lea r14, [rel line_end]
    sub r14, rbx                ; number of bytes in the line
.write_more:
    mov eax, SYS_WRITE
    mov edi, STDOUT
    mov rsi, rbx
    mov rdx, r14
    syscall
    test rax, rax
    js .write_failed
    jz .write_failed
    add rbx, rax
    sub r14, rax
    jnz .write_more

    add r12, 8                  ; each value is eight bytes
    jmp .next_value

.done:
    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov eax, SYS_WRITE
    mov edi, STDERR
    lea rsi, [rel error_text]
    mov edx, error_len
    syscall

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
```

The `values` table holds eight `dq` (eight-byte) values, and the label
`values_end` marks the address just past it. The outer loop tests at the
top, comparing the current address in `r12` with that end address using
`jae`, because addresses are unsigned.

For each value, `rbx` starts at the last byte of the 24-byte `line` buffer,
which receives the newline. The longest line is the minimum value: a sign,
19 digits, and a newline, 21 bytes, so 24 is enough. The digit loop tests
at the bottom, so zero produces the single digit `0`. `add dl, '0'` turns a
remainder from 0 to 9 into the character code of that digit. The digit loop
uses `rcx` for the divisor; that is safe because the loop makes no system
call. The values that must survive the `write` loop, the table address in
`r12` and the original value in `r13`, are in registers the kernel
preserves. After the digits, the sign of the original value in `r13`
decides whether to add a minus sign.

The `write` loop is Chapter 5's, writing from `rbx` to the end of the
buffer.

## 6.7 Test the edges

The expected output comes from the shell's `printf`, which formats the same
values independently:

```sh
printf '%d\n' 0 7 -7 10 1000000007 -1 \
    9223372036854775807 -9223372036854775808 > expected.txt
./numbers | cmp - expected.txt
```

The values were chosen for their edges, not at random: zero, which needs the
bottom-tested loop; a single digit; a negative single digit; 10, the first
two-digit number, which catches a loop that stops one digit early; a large
value; −1, whose bit pattern is all ones; and the largest and smallest
64-bit values.

A `test.sh` in the style of Chapter 5 runs the program, compares the
output, checks the status, and checks the error path with `/dev/full`. The
code for this chapter includes it, with a `Makefile` whose `make test`
runs it. Two plausible mistakes show what the tests catch.

Delete `xor edx, edx`. The program prints `0`, then the shell reports a
floating point exception and the status is 136. The first division worked because `rdx` happened to be zero when the
program started. After it, `rdx` held the remainder plus `'0'`, and the next
dividend was so large that the quotient did not fit in 64 bits. A test that
used only the value 0 would have passed.

Replace `xor edx, edx` with `cqo` and `div` with `idiv`, which looks like
the correct signed version of the code. Every line is right except the last:

```text
-'..--).0-*(+,))+(0(
```

For the minimum value, `neg` left a negative bit pattern in `rax`; `cqo`
extended it as negative, `idiv` produced negative remainders, and adding
`'0'` to them produced punctuation. Only the edge-case value reveals this
mistake, which is why it is in the table.

## 6.8 Ask the agent about value ranges

Most arithmetic bugs are range bugs: a value that is larger, smaller, or of
a different signedness than the code assumed. Ask the agent to state the
ranges explicitly, then check the code against them:

> For each register that holds a number in this loop, state whether it is
> signed or unsigned and its possible range. For each conditional jump,
> name the instruction that set the flags it reads and confirm that no
> instruction in between changes them. For each `div` or `idiv`, show how
> `rdx` is prepared and why the quotient fits in 64 bits. List the input
> values that exercise each edge.

Review the answer and the code with the same questions:

- Does each jump use the signed or unsigned form that matches the data?
- Is `rdx` set immediately before each division, and does a `mul` or
  `div` destroy an `rdx` value that is still needed?
- Can a negation, addition, or multiplication overflow, and what happens if
  it does?
- Do the tests include zero, the boundaries of each range, and the first
  value that needs one more digit, bit, or byte?

The conversion code in this chapter is written inline, inside the loop that
uses it. The next chapter turns it, and the `write` loop, into functions
that follow the System V AMD64 calling convention, so that any program can
call them, and shows the stack rules that make those calls safe.
