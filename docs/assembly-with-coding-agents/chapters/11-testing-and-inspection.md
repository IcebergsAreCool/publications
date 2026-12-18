# Chapter 11: Testing behavior and inspecting machine code

A specification says what correct means. Tests decide whether a particular
implementation is correct, and in assembly they have more to check than in
most languages: not only the results, but also the promises a function makes
to its caller, such as the registers it preserves and the memory it reads.
This chapter tests an implementation of `count_buffer` from Chapter 10 in
four ways: against the specification's examples, against the reference
model on random input, against the ABI, and against the memory bounds. It
then inspects the machine code itself, and shows that each kind of test
catches a mistake the others miss.

## 11.1 Three levels of evidence

Earlier chapters tested programs from the outside: run the executable,
compare its output and exit status. That remains the final evidence for a
program, and Chapter 14 uses it. For a single function, two more levels are
available:

| Level | Tool | Answers |
| --- | --- | --- |
| Program behavior | shell scripts | Does the program do what its user expects? |
| Function behavior | a C test harness | Does the function return the right results for each input, and keep its ABI promises? |
| Machine code | `nm`, `objdump` | Does the object file contain only what the specification allows? |

A C harness is the natural way to test an assembly function. C can call it
through the prototype in `counts.h`, build test inputs easily, and compare
structures; Chapter 9 showed that the two link together without ceremony.

## 11.2 The implementation under test

This implementation follows the specification with a byte-at-a-time loop.
Save it as `count.asm`:

```nasm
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
```

The function loads three fields into caller-saved registers, processes the
buffer, and stores them back. It updates `bytes` directly, because that
field depends only on the length. The loop tests at the top, so a length of
zero reads no byte. The whitespace check uses Chapter 8's technique: after
subtracting 9, the bytes tab to carriage return become 0 to 4, and one
unsigned comparison separates them from every other value.

## 11.3 A C harness for assembly functions

The harness, `test_count.c`, calls the function under test through one
helper, so that every call also checks the ABI (Section 11.5):

```c
/* Call the function under test through the ABI check. */
static void count(struct counts *counts, const void *buffer, size_t length)
{
    unsigned violations = count_buffer_checked(counts, buffer, length);

    if (violations != 0) {
        printf("FAIL  ABI violation mask 0x%x (length %zu)\n",
               violations, length);
        failures++;
    }
}
```

The first test runs the example table from the specification. Each row of
the table becomes an entry in an array:

```c
static const struct example examples[] = {
    { "empty", "", 0, NULL, 0, { 0, 0, 0, 0 } },
    { "hello world", "hello world\n", 12, NULL, 0, { 1, 2, 12, 0 } },
    { "spaces around a", "  a  ", 5, NULL, 0, { 0, 1, 5, 0 } },
    { "word split across calls", "a", 1, "b", 1, { 0, 1, 2, 1 } },
    /* ... one entry per row of the table in count_buffer.md ... */
};
```

Each entry holds a name, one or two buffers with their lengths, and the
expected structure. The test starts from a zeroed structure, makes one or
two calls, and prints `ok` or `FAIL` with both structures. Copying the table
from the specification, rather than computing the expected values with the
implementation, is what makes it a test of the implementation.

## 11.4 Compare with the reference model on random input

Examples check the cases someone thought of. *Differential testing* checks
the cases nobody thought of: run the implementation and the reference model
on the same input and compare the results. The input generator decides how
good the test is, so it mixes three kinds of bytes: whitespace, letters, and
arbitrary values from 0 to 255:

```c
static uint64_t random_state = 0x9e3779b97f4a7c15u;

static uint64_t next_random(void)
{
    /* xorshift64: a fixed seed makes every run test the same inputs. */
    random_state ^= random_state << 13;
    random_state ^= random_state >> 7;
    random_state ^= random_state << 17;
    return random_state;
}

static unsigned char random_byte(void)
{
    switch (next_random() % 4) {
    case 0:
        return (unsigned char)" \t\n\v\f\r"[next_random() % 6];
    case 1:
        return (unsigned char)('a' + next_random() % 26);
    default:
        return (unsigned char)next_random();      /* any byte value */
    }
}
```

Letters alone would never test the zero byte or the high bytes; arbitrary
bytes alone would rarely produce long runs of whitespace. The fixed seed
makes the test reproducible: every run checks the same inputs, so a failure
can be repeated and debugged.

The state that crosses calls is the hardest part of the specification, so
the test also splits each input at random points, including empty pieces,
and compares after every call:

```c
static void run_random(void)
{
    static unsigned char buffer[4096];
    const int trials = 2000;

    for (int trial = 0; trial < trials; trial++) {
        size_t length = next_random() % (sizeof buffer + 1);
        struct counts got = { 0 }, want = { 0 };

        for (size_t i = 0; i < length; i++)
            buffer[i] = random_byte();
        for (size_t at = 0; at < length;) {
            size_t piece = next_random() % (length - at + 1);

            count(&got, buffer + at, piece);
            count_buffer_reference(&want, buffer + at, piece);
            if (!same(&got, &want)) {
                printf("FAIL  random trial %d: length %zu, piece at %zu, "
                       "%zu bytes\n", trial, length, at, piece);
                print_counts("got ", &got);
                print_counts("want", &want);
                failures++;
                return;
            }
            at += piece;
        }
    }
    printf("ok    random: %d inputs match the reference model\n", trials);
}
```

On failure, the test stops and prints where: the trial, the input length,
and the piece that produced the first difference. That is the starting
point for debugging in Chapter 12.

## 11.5 Check the ABI promises

The specification promises that `count_buffer` preserves the callee-saved
registers and leaves the direction flag clear. A test of the results cannot
see either promise: a function that overwrites `rbx` returns correct counts,
and breaks only its caller. The check needs a small piece of assembly that
sets the callee-saved registers to known values, calls the function, and
compares. Save it as `abi_check.asm`:

```nasm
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
```

The wrapper passes `rdi`, `rsi`, and `rdx` through untouched, so it has the
same arguments as `count_buffer`. It saves the callee-saved registers for
its own caller, then loads a distinct value into each, so that a mismatch
identifies the register. A NASM macro, `expect`, generates the comparison
for each register; `%%kept` makes a label unique to each use of the macro.
The saved `rsp` lives in memory, because no register is guaranteed to
survive a function that breaks the rules. `pushfq` pushes the flags register
so that the direction flag can be tested.

The wrapper is itself assembly that follows the rules it checks. Its six
pushes plus the return address make 56 bytes, so `sub rsp, 8` restores the
alignment for the call.

## 11.6 Check memory bounds with guard pages

“Reads only `buffer[0]` to `buffer[length - 1]`” is the hardest promise to
test, because reading one byte too many usually does nothing visible. The
byte after a buffer is normally readable memory, and its value changes the
result only sometimes.

The harness makes the extra read visible. It maps three pages of memory and
makes the first and last inaccessible, so that any access to them crashes
the process. Buffers placed at the very end of the middle page, or at its
very start, then have no readable neighbor:

```c
static void run_guard_pages(void)
{
    size_t page = (size_t)sysconf(_SC_PAGESIZE);
    unsigned char *area = mmap(NULL, 3 * page, PROT_READ | PROT_WRITE,
                               MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);

    if (area == MAP_FAILED || mprotect(area, page, PROT_NONE) != 0 ||
        mprotect(area + 2 * page, page, PROT_NONE) != 0) {
        fail("guard pages: cannot set up memory");
        return;
    }
    unsigned char *start = area + page;           /* after a guard page */
    unsigned char *end = area + 2 * page;         /* before a guard page */
    memset(start, 'x', page);

    printf("..    guard pages: a crash here means a read outside the buffer\n");
    fflush(stdout);
    for (size_t length = 0; length <= page; length++) {
        struct counts at_end = { 0 }, at_start = { 0 };

        count(&at_end, end - length, length);
        count(&at_start, start, length);
        if (at_end.bytes != length || at_start.bytes != length ||
            at_end.words != (length > 0)) {
            fail("guard pages: wrong counts");
            return;
        }
    }
    struct counts empty = { 0 };
    count(&empty, NULL, 0);
    count(&empty, end, 0);
    printf("ok    guard pages: no read outside the buffer\n");
    munmap(area, 3 * page);
}
```

The test tries every length from zero to a full page in both positions. The
last two calls pass a zero length with a null pointer and with the address
of the guard page itself; the specification says such a buffer is not read,
and the guard page enforces it. A read outside the buffer ends the test with
a segmentation fault, and the line printed just before it says what the
crash means. The `fflush` makes sure that line is written before a crash can
discard it.

## 11.7 Inspect the machine code

Some promises in the specification are about what the function does not
contain: no calls, no stack use, no callee-saved registers. Those can be
checked in the object file without running anything. Save this script as
`inspect.sh`:

```bash
#!/bin/bash
# Static checks of an object file that implements count_buffer.
set -u

object=${1:-count.o}
failures=0

check() {    # check DESCRIPTION COMMAND...
    local description=$1
    shift
    if "$@"; then
        printf 'ok    %s\n' "$description"
    else
        printf 'FAIL  %s\n' "$description"
        failures=$((failures + 1))
    fi
}

listing=$(objdump -d --no-show-raw-insn -Mintel "$object" | grep -P '^\s+[0-9a-f]+:')
absent() {    # absent PATTERN: no instruction in the listing matches
    ! grep -qP "$1" <<< "$listing"
}

check "exports only count_buffer" \
    test "$(nm -g --defined-only "$object" | awk '{ print $3 }')" = count_buffer
check "has no undefined symbols" test -z "$(nm -u "$object")"
check "calls nothing" absent '\bcall\b'
check "uses no stack" absent '\b(push|pop|rsp|esp)\b'
check "leaves callee-saved registers alone" \
    absent '\b([re]?bx|bl|bh|[re]?bp|bpl|r1[2-5][dwb]?)\b'
printf '..    %s instructions\n' "$(wc -l <<< "$listing")"

if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
```

`nm -g --defined-only` lists the global symbols the object defines, and
`nm -u` the symbols it needs from elsewhere. The disassembly checks search
the instructions for forbidden mnemonics and register names, including
their smaller forms such as `ebx` and `r12d`. They are deliberately strict:
the specification says the function uses no stack and changes no
callee-saved register, so even a correct save and restore would be a
deviation worth discussing. For a function whose specification allows them,
the ABI check in Section 11.5 is the right test instead.

The instruction count is not a check, but a number worth watching. A
rewrite that doubles it deserves a question about why.

## 11.8 Build and run everything

The `Makefile` builds the harness from the C files and the two assembly
files, and `make test` runs the inspection, then the harness:

```make
AS      := nasm
ASFLAGS := -f elf64 -Werror
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2
LDFLAGS := -Wl,--fatal-warnings

OBJECTS := test_count.o reference.o count.o abi_check.o

test_count: $(OBJECTS)
	$(CC) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: test_count count.o
	bash inspect.sh count.o
	timeout 60 ./test_count

clean:
	rm -f test_count *.o

.PHONY: test clean
```

For the implementation in Section 11.2, the output ends:

```text
ok    example: empty call keeps in_word
ok    random: 2000 inputs match the reference model
..    guard pages: a crash here means a read outside the buffer
ok    guard pages: no read outside the buffer
```

## 11.9 Show that each test can fail

A test suite earns trust by failing when the code is wrong. Each change in
this table is a small, plausible mistake in `count.asm`. Every one passes
the assembler, and each is caught by a different combination of tests:

| Change to `count.asm` | Caught by |
| --- | --- |
| `xor r10d, r10d` instead of loading `in_word` | two examples (the split word and the empty call), and the random test |
| `jb` instead of `jbe`, so carriage return counts as a word byte | the random test only |
| `ja` instead of `jae`, which reads one byte past the end | five examples and the random test, then a crash at the guard pages |
| `rbx` instead of `r11` for the end address | `inspect.sh`; the ABI check, with mask `0x1` on every call |
| every byte up to 32 treated as whitespace | the zero-byte example and the random test |

The second row shows why examples are not enough: no example contains a
carriage return directly before a word byte. The example table could gain
such a row, but the random test found the mistake without anyone predicting
it. The third row shows why the guard pages matter: the counts are wrong
only when the byte after the buffer happens to be a word byte, while the
crash is certain. The fourth row is a function that computes every count
correctly and would still corrupt its caller.

Run this exercise whenever an agent delivers tests. Break the code in a way
the tests are meant to catch, and confirm that they do.

## 11.10 Ask the agent for tests, and review them

Agents write tests quickly, and the tests have the same failure modes as
any agent-written code, plus two of their own. A test can compute its
expected values with the code under test, which makes it pass by
construction. And a test can be weakened, by loosening a comparison or
deleting a case, to make a failing build pass. Prompt against both:

> Add tests for `count_buffer` to `test_count.c`. Take expected values only
> from `count_buffer.md` or from `count_buffer_reference`, never from
> `count_buffer` itself. Do not remove or change existing checks. For each
> new test, name the requirement in the specification it covers and a
> change to `count.asm` that it would catch. Run `make test` and show the
> output.

Review the tests with these questions:

- Where does each expected value come from?
- Does each requirement in the specification have at least one test that
  would fail without it, including the preconditions and resource limits?
- Are random tests seeded, and does a failure print enough to reproduce it?
- Does every test run under a time limit?
- Did any existing check become weaker?
- For each test, can you name a mistake it would catch, and did you try one?

When a test fails, the harness prints the first difference. The next
chapter starts from such a failure and uses GDB to find its cause in the
machine state.
