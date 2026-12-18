# Chapter 8: Arrays, strings, and addressing modes

The programs so far have handled one value at a time, plus a table walked
with a pointer. Real input arrives as sequences: arrays of numbers, strings
of bytes, and the list of command-line arguments that every program
receives. This chapter covers the addressing modes that reach elements of a
sequence, the two common ways to know where a string ends, and the stack
layout that holds a program's arguments. The example program, `sum`, adds
the integers given on its command line, which means it must reject every
argument that is not one.

## 8.1 Addressing modes

A memory operand on x86-64 can combine up to four parts:

```text
[base + index*scale + displacement]
```

`base` and `index` are registers, `scale` is 1, 2, 4, or 8, and
`displacement` is a constant. Any part may be left out:

| Operand | Address | Typical use |
| --- | --- | --- |
| `[rbx]` | `rbx` | a pointer |
| `[rbx + 16]` | `rbx + 16` | a field at a fixed offset |
| `[rbx + rcx]` | `rbx + rcx` | byte `rcx` of a string |
| `[rbx + 8*rcx]` | `rbx + 8*rcx` | element `rcx` of an array of eight-byte values |
| `[rbx + 8*rcx + 8]` | `rbx + 8*rcx + 8` | element `rcx + 1` of that array |
| `[rel label]` | `label`, relative to `rip` | a variable in the program's data |

The scale lets an index count elements instead of bytes: for an array of
eight-byte values, element `i` is at `base + 8*i`. Choose the scale from the
element size, and the operand size from the same element size, so that
`mov rax, [rbx + 8*rcx]` reads exactly one element.

`lea` computes the same address without accessing memory, which makes it
useful for arithmetic: `lea rax, [rbx + 8*rcx]` computes an element's
address, and `lea rax, [rax + 4*rax]` multiplies `rax` by five. It changes
no flags.

One combination is not available. A `rip`-relative operand cannot have an
index register. `mov rax, [rel values + 8*rcx]` asks for something the
processor cannot encode, and NASM falls back to an absolute address with
only a warning:

```text
values.asm:4: warning: indirect address displacements cannot be RIP-relative [-w+other]
```

The result works in the statically linked programs built so far, and fails
to link once the code must be position-independent, as Chapter 9 shows.
Load the address first, then index from it:

```nasm
lea rbx, [rel values]
mov rax, [rbx + 8*rcx]
```

To make the build stop on warnings like this one, add `-Werror` to NASM's
flags. None of the book's examples produce warnings, so this changes
nothing until a warning appears. The `Makefile` in this chapter does it.

## 8.2 Arrays

An array is a sequence of equally sized elements at consecutive addresses.
Assembly records nothing else about it: not its length, not its element
type, not where it ends. The code must carry that information, usually as
either an element count or an end address, and every access must stay
within it.

Chapter 6 walked its `values` array with a pointer and an end address:

```nasm
lea r12, [rel values]
.next_value:
    lea rax, [rel values_end]
    cmp r12, rax
    jae .done
    mov r13, [r12]
    ; ...
    add r12, 8
    jmp .next_value
```

With an index instead of a pointer, the same loop compares the index with a
count and lets the addressing mode do the multiplication:

```nasm
lea rbx, [rel values]
xor ecx, ecx                    ; index
.next_value:
    cmp rcx, VALUE_COUNT
    jae .done
    mov rax, [rbx + 8*rcx]
    ; ...
    inc rcx
    jmp .next_value
```

Either way, the bound check uses an unsigned jump, because addresses and
counts are unsigned. A negative index compared with a signed jump passes the
check and reads before the start of the array.

## 8.3 Strings are bytes

A string is an array of bytes. There are two common ways to know its
length. A *length-counted* string carries its length separately, as every
`write` call so far has: an address in `rsi`, a count in `rdx`. A
*zero-terminated* string ends at the first byte with the value zero, the
convention used by C and by the strings the kernel gives a program at
startup.

Finding the length of a zero-terminated string means scanning for the zero:

```nasm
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
```

`[rdi + rax]` uses the count so far as the index. `byte` tells NASM to
compare one byte; without it, the operand size would be ambiguous.

When reading a byte into a register for arithmetic, use `movzx`, which
zero-extends it to the full register: `movzx ecx, byte [rdi]` leaves the
byte in the low eight bits of `rcx` and zeros in the rest. A plain
`mov cl, [rdi]` changes only the low eight bits and keeps whatever was in
the others, so a later comparison of `ecx` sees leftover bits.

x86-64 also has *string instructions* that process memory with an implicit
pointer. `repne scasb` compares the byte at `[rdi]` with `al`, advances
`rdi`, and repeats until they are equal or `rcx` reaches zero:

```nasm
    xor eax, eax                ; al = 0: the byte to search for
    mov rcx, -1                 ; no limit on the count
    repne scasb                 ; compare [rdi] with al, advance rdi
    not rcx                     ; rcx = length + 1
    dec rcx
```

The instruction advances `rdi` upward only if the direction flag is clear,
which the ABI guarantees at function entry. The loop version is easier to
read and review, and its performance is adequate for the strings in this
book. If an agent proposes a string instruction, ask it to explain each
implicit register it reads and writes, then check that explanation against
the instruction reference.

## 8.4 Command-line arguments are on the stack

When the kernel starts a program, it places the command-line arguments on
the stack. At `_start`, `rsp` points to this layout:

| Address | Contents |
| --- | --- |
| `rsp` | `argc`, the number of arguments, including the program name |
| `rsp + 8` | `argv[0]`, address of the program name |
| `rsp + 8 + 8*i` | `argv[i]`, address of argument `i` |
| `rsp + 8 + 8*argc` | zero, marking the end of `argv` |
| above that | the environment strings' addresses, then another zero |

Each `argv` entry is the address of a zero-terminated string. With
`rbx` holding the value of `rsp` at entry, argument `i` is at
`[rbx + 8*i + 8]`: base `rbx`, index `i` scaled by the size of an address,
and a displacement of eight to skip `argc`. The arguments are text: `./sum
12` passes the three bytes `1`, `2`, and zero, not the number 12.

## 8.5 Parse a number without trusting the input

Converting an argument to a number is where a program meets input it does
not control. The specification of `parse_i64` states exactly what it
accepts and what happens otherwise:

- An optional `-`, followed by one or more digits `0` to `9`, and nothing
  else.
- A value from −9223372036854775808 to 9223372036854775807.
- Anything else, including an empty string, a lone `-`, a leading `+`,
  spaces, or a value out of range, is rejected without changing the result.

Here is an implementation. Save it, with `string_length`, as `strings.asm`:

```nasm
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
```

The function returns two things: a status in `eax` and, on success, a value
stored through the pointer in `rsi`. Returning the value through memory
keeps “invalid” distinct from every possible number.

Three techniques carry the correctness argument.

The digit check uses one unsigned comparison. After `sub ecx, '0'`, a digit
becomes 0 to 9. A byte above `'9'` becomes a number above 9. A byte below
`'0'`, such as `/` or `+`, becomes negative, which as an unsigned number is
very large. `ja` therefore rejects both kinds with one jump.

The value is accumulated as a negative number: each step multiplies by 10
and subtracts the digit. The negative range is one larger than the positive
range, so every valid value, including −9223372036854775808, can be built
without overflowing. A positive result is negated at the end, and `neg`
sets the overflow flag in exactly one case: 9223372036854775808, which has
no positive 64-bit representation.

Every operation that can overflow is followed by `jo`. `imul` sets the
overflow flag when the product does not fit, `sub` when the difference does
not fit, and `neg` for the one value it cannot negate.

## 8.6 The `sum` program

`sum` parses each argument and adds it to a running total. It reports
invalid arguments and an out-of-range total with distinct exit statuses:

| Status | Meaning |
| --- | --- |
| 0 | the sum was written |
| 1 | the sum could not be written |
| 2 | an argument is not a valid integer |
| 3 | the sum is outside the 64-bit signed range |

Save the program as `sum.asm`. It uses `print_i64` and `write_all` from
Chapter 7:

```nasm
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
```

The program saves the entry value of `rsp` in `rbx` before changing `rsp`,
so the arguments stay reachable at fixed offsets from `rbx`. `sub rsp, 16`
reserves a local variable for `parse_i64`'s result; because `rsp` was a
multiple of 16 at entry, it still is at each `call`. All loop state lives
in callee-saved registers: `rbx`, `r12` to `r15`.

The error message for an invalid argument quotes the argument, so the user
can see which one was rejected. The program writes it in three pieces,
because the argument's length is known only at run time. The first invalid
argument ends the program; later arguments are not examined.

The `Makefile` adds `strings.o` to the objects and `-Werror` to NASM's
flags:

```make
AS      := nasm
ASFLAGS := -f elf64 -Werror
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

OBJECTS := sum.o strings.o format.o io.o

sum: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

test: sum
	bash test.sh

clean:
	rm -f sum *.o

.PHONY: test clean
```

## 8.7 Test a table of inputs

A parser has many inputs worth testing, so `test.sh` describes each case as
one line: the expected status, standard output, and standard error, then the
arguments. The helper that runs a case is the only new code:

```bash
case_() {    # case_ STATUS OUTPUT ERROR ARGUMENT...
    local want_status=$1 want_out=$2 want_err=$3
    shift 3
    timeout 10 ./sum "$@" > out.txt 2> err.txt
    local status=$?
    if [ "$status" -eq "$want_status" ] && same out.txt "$want_out" &&
        same err.txt "$want_err"; then
        printf 'ok    sum %s\n' "$*"
    else
        printf 'FAIL  sum %s (status %s)\n' "$*" "$status"
        failures=$((failures + 1))
    fi
}
```

`same FILE TEXT` checks that a file holds the text and a newline, or is
empty when the text is empty. The cases themselves read like a
specification:

```bash
max=9223372036854775807
min=-9223372036854775808
bad='sum: not a valid integer: '
range='sum: result out of range'

case_ 0 0             ''
case_ 0 6             ''              1 2 3
case_ 0 -2            ''              -5 3
case_ 0 "$max"        ''              "$max"
case_ 0 "$min"        ''              "$min"
case_ 0 -1            ''              "$max" "$min"
case_ 0 0             ''              -0
case_ 3 ''            "$range"        "$max" 1
case_ 3 ''            "$range"        "$min" -1
case_ 2 ''            "${bad}9223372036854775808"   9223372036854775808
case_ 2 ''            "${bad}-9223372036854775809"  -9223372036854775809
case_ 2 ''            "${bad}99999999999999999999"  99999999999999999999
case_ 2 ''            "${bad}12a"     12a
case_ 2 ''            "${bad}"        ''
case_ 2 ''            "${bad}-"       -
case_ 2 ''            "${bad}+5"      +5
case_ 2 ''            "${bad}1/2"     1/2
case_ 2 ''            "${bad}1:2"     1:2
case_ 2 ''            "${bad}x"       5 x 7
```

The complete script, in the code for this chapter, adds the `/dev/full`
check for the output error. Each case targets an edge: the boundaries of the
range and one beyond each, an empty argument, a sign without digits, and the
bytes immediately below and above the digits in ASCII, `/` and `:`.

Break the parser on purpose to see which cases matter:

| Change to `parse_i64` | Cases that fail |
| --- | --- |
| `jg` instead of `ja` in the digit check | `+5` and `1/2`, which are then accepted |
| `add rax, rcx` instead of `sub rax, rcx` | seven cases: every valid sum except `0` and `-0`, and both out-of-range sums |
| delete the `jo` after `imul` | `99999999999999999999` only |

The last row is the instructive one. Without the 20-digit case, the table
passes even with that `jo` deleted: every other out-of-range value
overflows in the final subtraction or negation, never in the
multiplication. With the check removed, `sum 99999999999999999999` prints
`7766279631452241919`. The 20-digit case exists because breaking the code
showed that no other case covered that instruction. When an agent writes
tests, try the same exercise: delete one check from the code and see
whether any test notices.

## 8.8 Review memory access

Every memory operand is a claim about an address and a size. Review each
one with these questions:

- What is the base, and is it the address the comment says?
- Does the scale match the element size, and does the operand size match
  too: `byte`, `word`, `dword`, or `qword`?
- What bounds the index or pointer, and is the bound checked with an
  unsigned jump before the access?
- For a zero-terminated string, can the scan run past the end of the
  memory the string occupies?
- For a buffer the code writes, is its size stated, and can the largest
  input exceed it?
- Is a byte read with `movzx` when it is used in a wider register?

Ask the agent for the same analysis, with its reasoning attached:

> For each memory operand in `parse_i64`, state the base, index, scale, and
> size, and the condition that keeps the address inside the string. List
> each instruction that can overflow and the check that follows it. Then
> propose one input that would exercise each check, and add any that are
> missing from `test.sh`.

The functions in this book so far call only each other. The next chapter
connects them to C: calling functions in the C library from assembly, and
calling assembly functions from C, which is also how Chapter 11 will test
them.
