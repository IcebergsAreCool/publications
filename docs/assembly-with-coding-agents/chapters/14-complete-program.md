# Chapter 14: A complete command-line program, from brief to verified build

This chapter builds one program from start to finish, using every part of
the method the book has developed: a brief from a user, a specification
written before any code, tests written against the specification, an
implementation assembled from reviewed parts, a review, and a build that
checks all of it with one command. The program is `wcount`, a small cousin
of `wc` that counts lines, words, and bytes. Its core, `count_buffer`, was
specified in Chapter 10 and tested in Chapter 11. What remains is
everything a real program needs around it: reading files, handling their
errors, formatting output, and reporting failures through exit statuses.

## 14.1 The brief

Requests rarely arrive as specifications. This one arrived as a sentence:

> We need a tiny `wc` replacement for our minimal container images: no C
> library, counts lines, words, and bytes for the files you give it, or for
> standard input. It must not lie about failures.

The brief fixes a few things: no C library, the three counts, files or
standard input. It leaves most things open: the output format, what “not
lie about failures” means, what happens with several files, and whether the
program must match `wc` exactly. Those are decisions, and the specification
is where they are made. Asking an agent to write the program from the brief
alone would let it make them silently.

A useful first step is to ask the agent for questions rather than code:

> Here is a brief for a command-line program. Do not write code. List the
> decisions a specification must make before implementation can start, and
> for each, propose a default with a one-line reason. Mark any decision that
> depends on information only the requester has.

The answers become a draft. The decisions below were settled with the
requester: plain single-space output instead of `wc`'s columns, a total line
for several files, one exit status for input problems and another for
output problems, and no options.

## 14.2 The specification

The specification lives next to the code as `wcount.md`. It refers to
Chapter 10's `count_buffer.md` for the definitions of lines and words,
rather than repeating them:

````markdown
# Specification: `wcount`

## Purpose

Count lines, words, and bytes in files or standard input.

## Usage

```text
wcount [FILE]...
```

## Behavior

- With no arguments, read standard input to its end and write one line:
  `LINES WORDS BYTES`.
- With arguments, treat each as a file name, in order. For each file that
  can be opened and read to its end, write `LINES WORDS BYTES NAME`.
- With more than one argument, write a final line `LINES WORDS BYTES total`,
  with the sums over the files that were counted successfully.
- Fields are decimal numbers separated by single spaces; each line ends
  with a newline. There is no padding.
- Lines, words, and bytes are defined as in `count_buffer.md`.

## Errors

- A file that cannot be opened: write `wcount: NAME: cannot open` to
  standard error, write no counts for it, and continue with the next file.
- A file, or standard input, that cannot be read to its end: write
  `wcount: NAME: cannot read` to standard error (NAME is `standard input`
  for standard input), write no counts for it, and continue.
- Standard output cannot be written: write
  `wcount: cannot write to standard output` to standard error and stop.

## Exit status

| Status | Meaning |
| --- | --- |
| 0 | every input was counted and every line written |
| 1 | at least one input could not be opened or read |
| 2 | standard output could not be written |

## Resources

- Reads input in pieces of at most 64 KiB, with a buffer in `.bss`.
- Closes each file after reading it.
- Uses only Linux system calls; no C library.
- The executable has a non-executable stack, no writable and executable
  segment, and no text relocations.

## Non-goals

- No options. An argument that starts with `-` is a file name; `-` does not
  mean standard input.
- No locale or multibyte character handling.
- No column alignment; output matches `wc` only after normalizing spaces.
- No retry after `EINTR`; the program installs no signal handlers.

## Evidence

`make test` runs:

- the static inspection and unit tests of `count_buffer` (Chapter 11),
- behavior tests comparing each output with `refcount`, built on the
  reference model, for text larger than the read buffer, binary data, and
  an empty file,
- tests of every error and exit status above,
- `check_binary.sh` on the linked executable.
````

“It must not lie about failures” has become four concrete rules: errors go
to standard error with the file's name, a failed file prints no counts, a
failed file is left out of the total, and the exit status distinguishes
success, input problems, and output problems. Each rule is something a test
can check.

The non-goals carry as much weight as the behavior. Without them, an agent
might reasonably add `-l` and `-w` options, treat `-` as standard input as
`wc` does, or pad the columns to match `wc`'s output. Each would be more
code to review and test, for a feature nobody asked for.

## 14.3 Plan the pieces

Most of the program already exists and has been tested:

| Piece | From | Purpose |
| --- | --- | --- |
| `count_buffer` | Chapter 11, `count.asm` | count one buffer, carrying state across calls |
| `write_all` | Chapter 7, `io.asm` | write a whole buffer, or report the error |
| `format_i64` | Chapter 7, `format.asm` | format a number as decimal text |
| `string_length` | Chapter 8, `strings.asm` | length of a file name |

The new code is in one file, `wcount.asm`: a function that reads a file to
its end, a function that writes one line of counts, a function that reports
an error, and the program's entry point. `linux.inc` gains the numbers of
the `read`, `open`, and `close` system calls and the `O_RDONLY` flag, all
taken from `unistd_64.h` and `fcntl.h`:

```nasm
; Linux x86-64 constants used by the examples.

SYS_READ  equ 0
SYS_WRITE equ 1
SYS_OPEN  equ 2
SYS_CLOSE equ 3
SYS_EXIT  equ 60

STDIN  equ 0
STDOUT equ 1
STDERR equ 2

O_RDONLY equ 0

EIO equ 5
```

Splitting the work this way also splits the agent tasks. Each new function
can be requested, reviewed, and tested on its own, against a contract
comment written first, as Chapter 7 recommended.

## 14.4 Tests before code

The tests need an oracle: a trusted way to compute the expected counts for
any input. Chapter 10's reference model is one, so a short C program wraps
it as a command. Save it as `refcount.c`:

```c
/* refcount: print "lines words bytes" for standard input, computed with
   the reference model of count_buffer. Used as the test oracle. */
#include <inttypes.h>
#include <stdio.h>

#include "counts.h"

int main(void)
{
    static unsigned char buffer[4096];
    struct counts counts = { 0 };
    size_t length;

    while ((length = fread(buffer, 1, sizeof buffer, stdin)) > 0)
        count_buffer_reference(&counts, buffer, length);
    if (ferror(stdin)) {
        perror("refcount");
        return 1;
    }
    printf("%" PRIu64 " %" PRIu64 " %" PRIu64 "\n",
           counts.lines, counts.words, counts.bytes);
    return 0;
}
```

`refcount` prints the three counts for its standard input, computed by the
model, not by any code under test. The behavior tests compare `wcount`'s
output with it.

The test data is generated by the test script, so that it is the same on
every run and needs no files in the repository. Each item has a purpose:

- `text.txt`, 200,000 lines of text, about 5 MB. It is much larger than the
  64 KiB read buffer, so words and lines cross buffer boundaries many times.
  `strace -e trace=read` shows the program reading it in 65,536-byte pieces.
- `binary.gz`, compressed output of `seq`, made with `gzip -n` so that it has
  no timestamp. It contains every kind of byte, including zero bytes and
  bytes above 127.
- `empty.txt`, which must produce three zeros.
- `directory`, which `open` accepts but `read` rejects, the simplest way to
  produce a read error.

The test script, `test.sh`, follows the pattern of earlier chapters:

```bash
#!/bin/bash
# Behavior tests for wcount. Run from the directory that contains ./wcount
# and ./refcount.
set -u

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

same() {    # same FILE TEXT: FILE holds TEXT and a newline, or is empty
    if [ -z "$2" ]; then
        test ! -s "$1"
    else
        cmp -s "$1" <(printf '%s\n' "$2")
    fi
}

run() {    # run ARGUMENT...: run wcount, keeping output, errors, status
    timeout 10 ./wcount "$@" > out.txt 2> err.txt
    status=$?
}

# Test data: text larger than the 64 KiB read buffer, binary data, nothing.
mkdir -p data/directory
seq 1 200000 | sed 's/$/ apples and oranges/' > data/text.txt
seq 1 50000 | gzip -n > data/binary.gz
: > data/empty.txt
text=$(./refcount < data/text.txt)

for file in data/text.txt data/binary.gz data/empty.txt; do
    run "$file"
    check "$file exits with 0" test "$status" -eq 0
    check "$file matches the reference model" \
        same out.txt "$(./refcount < "$file") $file"
done

timeout 10 ./wcount < data/text.txt > out.txt 2> err.txt
check "standard input is counted without a name" same out.txt "$text"

run data/text.txt
check "ASCII text matches wc" \
    same out.txt "$(wc data/text.txt | awk '{ print $1, $2, $3, $4 }')"

run data/text.txt data/empty.txt
check "two files are followed by a total" cmp -s out.txt \
    <(printf '%s data/text.txt\n0 0 0 data/empty.txt\n%s total\n' "$text" "$text")

run data/missing.txt data/empty.txt
check "a missing file exits with 1" test "$status" -eq 1
check "a missing file is reported" \
    same err.txt 'wcount: data/missing.txt: cannot open'
check "later files are still counted" \
    cmp -s out.txt <(printf '0 0 0 data/empty.txt\n0 0 0 total\n')

run data/directory
check "an unreadable file exits with 1" test "$status" -eq 1
check "an unreadable file is reported" \
    same err.txt 'wcount: data/directory: cannot read'
check "an unreadable file prints no counts" test ! -s out.txt

timeout 10 ./wcount data/text.txt > /dev/full 2> err.txt
status=$?
check "an output error exits with 2" test "$status" -eq 2
check "an output error is reported" \
    same err.txt 'wcount: cannot write to standard output'

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
```

One check compares the output for ASCII text with `wc` itself, after
normalizing its column spacing with `awk`. That check documents the claim
that `wcount` agrees with `wc` on ordinary text. The reference model is the
real oracle; `wc` implementations differ in how they treat unusual bytes
and locales, which is why the specification does not promise to match them
on everything.

## 14.5 The implementation

The program, with its contract comments, is `wcount.asm`:

```nasm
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
```

The structure follows the plan. A few details carry the correctness
argument.

**Stack alignment.** Each function pushes three callee-saved registers,
which with the return address makes 32 bytes, so every `call` inside them is
aligned. `write_counts` also reserves 64 bytes for its text buffer, a
multiple of 16. `_start` begins aligned and reserves two 32-byte
structures. The contract comments state each function's stack use.

**Registers across calls.** Every value that must survive a call or a
system call lives in a callee-saved register, and `_start`'s comment lists
them. The one exception is deliberate: `count_file`'s result is needed after
the `close` system call, so it moves to `r8`. `close` is a system call, not
a function, and changes only `rax`, `rcx`, and `r11`; keeping the result in
`rcx` would lose it, as Section 14.7 shows.

**Formatting from the right.** `write_counts` formats the three numbers
into one buffer from its end toward its start, `bytes` first, using the
address `format_i64` returns as the end for the next number. The comment
records why 64 bytes are enough: at most three 20-character numbers and two
spaces.

**Counting only what was read.** `count_file` passes `read`'s return value,
not the buffer size, as the length. A read can return fewer bytes than
requested at any time, not only at the end of a file.

**Errors.** A file that cannot be opened or read produces a message through
`report` and sets the exit status to 1, and the loop continues with the
next file. The per-file counts are zeroed before each file, and added to
the total only after the file's line has been written. An output error ends
the program at once with status 2, because further output would fail too.

The program also handles a case most people never think of: `argc` can be
zero, because a program can be started with an empty argument list. The
comparison `cmp r13, 1` followed by `ja .files` treats that case like no
arguments and reads standard input.

## 14.6 The verified build

The `Makefile` builds three programs: `wcount` itself, linked with `ld` and
no C library; `refcount`, the oracle; and Chapter 11's `test_count`, which
tests `count_buffer` on its own. `make test` then runs every check in the
book that applies:

```make
AS      := nasm
ASFLAGS := -f elf64 -Werror
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2

OBJECTS := wcount.o count.o format.o strings.o io.o

all: wcount refcount test_count

wcount: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

refcount: refcount.o reference.o
	$(CC) -o $@ $^

test_count: test_count.o reference.o count.o abi_check.o
	$(CC) -Wl,--fatal-warnings -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: all
	bash inspect.sh count.o
	timeout 60 ./test_count
	bash test.sh
	bash check_binary.sh wcount

clean:
	rm -rf wcount refcount test_count *.o data

.PHONY: all test clean
```

The `test` target runs four stages in order, and stops at the first that
fails: the static inspection of `count.o`, the unit tests of
`count_buffer`, the behavior tests of `wcount`, and the executable checks
from Chapter 13. A passing run ends like this:

```text
ok    an unreadable file exits with 1
ok    an unreadable file is reported
ok    an unreadable file prints no counts
ok    an output error exits with 2
ok    an output error is reported
ok    stack is marked non-executable
ok    no segment is both writable and executable
ok    no text relocations
```

“Verified” means exactly this: every requirement in the specification is
connected to a check, and every check passed on this build. It does not
mean the program is free of bugs; it means that the bugs that remain are in
places the specification and the tests did not reach, which tells the next
reviewer where to look.

## 14.7 Review and mutation

Chapter 13's review passes apply to `wcount.asm` as to any submission:
scope, contract, registers, memory, control flow, calls, evidence. Two
questions are specific to a whole program. Does every path end in an `exit`
with the specified status? And does every system call's result get checked,
or is there a stated reason not to? The `close` result is not checked: the
file was only read, so a failure to close it cannot lose data, and the
program exits soon after.

Then break the program on purpose to confirm that the tests guard it. Each
change in this table is a small, realistic mistake:

| Change to `wcount.asm` | Checks that fail |
| --- | --- |
| count `READ_SIZE` bytes instead of the number read | both reference comparisons with data, standard input, `wc`, and the total |
| omit the zeroing of each file's counts | the total for two files |
| print counts even when reading failed | all three unreadable-file checks |
| keep `count_file`'s result in `rcx` across `close` | every file is reported as unreadable |

The last row is Chapter 4's lesson in a new place: after `close`, `rcx`
holds the return address that `syscall` saved there, which is never zero,
so every file looks like a failure. The second row is caught only by the
two-file test, which is why that test exists. Run the same exercise on any
change an agent makes to the program: break what the change was supposed to
do, and check that a test notices.

## 14.8 What the agent did, and what you did

An agent can write almost all of this chapter's code. Given the
specification, the contract comments, and the existing functions, it can
produce `wcount.asm`, the test script, and the `Makefile` in minutes, and
it can explain each register and each system call along the way.

What it cannot do is decide what “correct” means. You turned a one-sentence
brief into a specification, chose what the program would not do, and wrote
down the exit statuses. You decided which tests count as evidence and where
the expected values come from. You reviewed the code against the
specification and the ABI, broke it on purpose to test the tests, and
accepted the build only when every check passed. Those decisions are the
part of the work that makes the program trustworthy, and they are the part
that stays with you.

That division is the method of this book. Ask for small, specified pieces.
Read every line of what comes back, with the machine model from Part I and
the conventions from Part II in mind. Treat assembler messages, linker
messages, test results, traces, and debugger state as the evidence they
are, and an agent's confident explanation as a claim to check against them.
Assembly makes every mistake explicit in the machine state; with the right
evidence, it also makes every mistake findable.
