# Chapter 5: Your first program: output, exit, and error cases

The programs so far have demonstrated one idea each. This chapter writes a
small program that does its job properly: it writes all of its output even
when the kernel accepts only part of it, reports failures on standard error,
and exits with a status that tells the caller whether it succeeded. The
program is short, but it has more ways to fail than lines of output, and
each one needs a test. That makes it a good first exercise in giving an
agent a specification and holding the result to it.

## 5.1 Start with a specification

The program, `emit`, writes a fixed block of text: 256 lines, each
containing `0123456789`. The text is deliberately boring. It is long enough
to be written in more than one piece, and easy to generate independently
for comparison. Before asking for code, write down what the program must do
in every case:

> Write `emit.asm`, an x86-64 Linux program in NASM syntax, entry point
> `_start`, no C runtime. It writes 256 lines of `0123456789` followed by a
> newline (2816 bytes) to standard output.
>
> - If `write` accepts fewer bytes than requested, write the rest, starting
>   from the first byte not yet written, until all bytes are written.
> - If `write` fails, write `emit: cannot write to standard output` followed
>   by a newline to standard error, and exit with status 1. Ignore a failure
>   of that error message itself.
> - If `write` returns zero, treat it as a failure.
> - On success, exit with status 0 and write nothing to standard error.
>
> Use named constants for system-call numbers, file descriptors, and exit
> statuses. Keep values that must survive a system call out of `rcx` and
> `r11`. Explain the register that holds each piece of loop state.

Every sentence in the list is observable: it describes output, an exit
status, or a stream, not an implementation. That makes each one testable,
and Section 5.5 tests all of them. The last paragraph carries forward the
review rules from Chapter 4.

## 5.2 Standard output, standard error, and exit statuses

A Linux process starts with three open file descriptors: 0 for standard
input, 1 for standard output, and 2 for standard error. Programs write their
results to standard output and their diagnostics to standard error, so that
a user can redirect one without the other. If `emit > data.txt` fails, the
error message should appear on the terminal, not inside `data.txt`, where
it would look like data.

The exit status tells the caller what happened without parsing any text.
Status 0 means success. Any other value means failure, and its meaning is up
to the program, so document it. A few ranges are best avoided because shells
use them: 126 and 127 report that a command could not be executed or found,
and 128 plus a signal number reports that a signal killed the program, as
the 139 of Chapter 3's segmentation fault did. Some programs follow
`<sysexits.h>`, which defines codes such as 74 for an input/output error;
many simply use 1 for any failure.

Chapter 4's `checked` program used the error number as its exit status. That
was useful for observing the error, but it makes the status's meaning depend
on kernel internals, and some error numbers fall in the ranges shells
reserve. `emit` instead uses one documented status, 1, and leaves the detail
to its message and to tools like `strace`.

## 5.3 A write can be partial

The manual page for `write` says that a successful call “may transfer fewer
than count bytes.” This is not an error: the call succeeded, and the return
value says how many bytes it wrote. The program must then call `write`
again for the remainder.

A loop that writes everything needs two pieces of state: the address of the
next byte to write and the number of bytes still to write. After each
successful call, it moves the address forward by the returned count and
subtracts the count from the remainder. It stops when the remainder reaches
zero, or when a call fails.

Two details decide whether such a loop is correct. First, both pieces of
state must survive the system call. Section 4.6 showed that `rcx` and `r11`
do not, so `emit` uses `rbx` and `r12`. Second, the loop must make progress.
A negative result is an error, not a count, and must not be added to the
address. A result of zero would leave the state unchanged and repeat the
same call forever; for `write` with a nonzero count it should not happen,
but treating it as a failure guarantees that the loop ends.

## 5.4 The program

This implementation follows the specification:

```nasm
SYS_WRITE equ 1
SYS_EXIT  equ 60

STDOUT equ 1
STDERR equ 2

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

section .rodata
message:
    times 256 db "0123456789", 10
message_len: equ $ - message

error_text: db "emit: cannot write to standard output", 10
error_len:  equ $ - error_text

section .text
_start:
    lea rbx, [rel message]      ; address of the next byte to write
    mov r12, message_len        ; number of bytes still to write

.write_more:
    mov eax, SYS_WRITE
    mov edi, STDOUT
    mov rsi, rbx
    mov rdx, r12
    syscall

    test rax, rax
    js .write_failed            ; negative: the call failed
    jz .write_failed            ; zero: no progress, stop rather than loop

    add rbx, rax                ; skip the bytes already written
    sub r12, rax
    jnz .write_more             ; some bytes remain

    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov eax, SYS_WRITE          ; report the failure; the result is
    mov edi, STDERR             ; ignored because there is nowhere
    lea rsi, [rel error_text]   ; else to report a failure of this
    mov edx, error_len          ; write
    syscall

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
```

`times 256` repeats the `db` line that follows it, so `message` is 256
copies of the eleven bytes `0123456789` and a newline: 2816 bytes in all.

Before the loop, `rbx` holds the address of the message and `r12` its
length. Each pass through `.write_more` passes the current address and
remainder to `write` in `rsi` and `rdx`. `test rax, rax` sets the sign flag
for a negative result and the zero flag for a zero result, and the two
conditional jumps read those flags before any other instruction changes
them. On success, `add` and `sub` update the loop state, and `sub` also sets
the zero flag when the remainder reaches zero, which is what `jnz` tests.

The error path writes the message to standard error and exits with status
1. It does not check the second `write`: if standard error is unusable
too, the exit status is the only report left.

Save the program as `emit.asm` and build it with the `Makefile` in
Section 5.5, or by hand as in Chapter 3.

## 5.5 Test every case

Each rule in the specification needs a case that would fail if the rule
were broken. Some cases are easy to arrange. Others need a way to make the
kernel misbehave on purpose.

The expected output comes from a different program, so the test does not
just compare `emit` with itself:

```sh
yes 0123456789 | head -n 256 > expected.txt
```

The failure cases use three mechanisms. A closed standard output makes
`write` fail with `EBADF`, as in Chapter 4. Writing to `/dev/full` makes it
fail with `ENOSPC`, “no space left on device.” A file-size limit produces a
genuine short write: with `ulimit -f 1`, Bash limits files the process
writes to 1024 bytes. The first `write` stores 1024 bytes and returns 1024,
and the next fails with `EFBIG`, “file too large.” The kernel also sends the
signal `SIGXFSZ`, which would kill the program with status 153; `trap ''
XFSZ` makes the shell ignore it, and the program inherits that setting.
`strace` shows the sequence:

```text
write(1, "0123456789\n0123456789\n0123456789"..., 2816) = 1024
write(1, "123456789\n0123456789\n0123456789\n"..., 1792) = -1 EFBIG (File too large)
--- SIGXFSZ {si_signo=SIGXFSZ, si_code=SI_USER, si_pid=93010, si_uid=1000} ---
write(2, "emit: cannot write to standard o"..., 38) = 38
exit(1)                                 = ?
```

The second `write` starts with `123456789`. Byte 1024 is the second byte of
line 94, so the loop resumed exactly where the first call stopped, and it
asked for the remaining 1792 bytes.

The size limit does not test the most important part of the loop, though:
after a short write, every later write fails too, so a loop that forgets to
advance its address would still pass. That needs a short write followed by
a successful one. GDB can arrange it. `catch syscall write` stops the
program as it enters the first `write`; changing `rdx` there makes the
kernel write only 1000 bytes, and the program sees a short write it must
complete:

```sh
gdb -q -batch -ex 'catch syscall write' -ex 'run > out.txt' \
    -ex 'set $rdx = 1000' -ex 'delete' -ex 'continue' ./emit
cmp expected.txt out.txt
```

`delete` removes the catchpoint, so later calls run normally. If the loop
is correct, `out.txt` matches `expected.txt`.

A script collects the cases, so you and the agent run the same checks.
Save it as `test.sh`:

```bash
#!/bin/bash
# Behavior tests for emit. Run from the directory that contains ./emit.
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

message='emit: cannot write to standard output'
yes 0123456789 | head -n 256 > expected.txt

timeout 10 ./emit > out.txt 2> err.txt
status=$?
check "normal run exits with 0" test "$status" -eq 0
check "normal run writes the full output" cmp -s expected.txt out.txt
check "normal run writes nothing to standard error" test ! -s err.txt

timeout 10 sh -c 'exec ./emit >&-' 2> err.txt
status=$?
check "closed output exits with 1" test "$status" -eq 1
check "closed output is reported" grep -qx "$message" err.txt

timeout 10 ./emit > /dev/full 2> err.txt
status=$?
check "full device exits with 1" test "$status" -eq 1
check "full device is reported" grep -qx "$message" err.txt

(ulimit -f 1; trap '' XFSZ; exec timeout 10 ./emit > out.txt 2> err.txt)
status=$?
check "size limit exits with 1" test "$status" -eq 1
check "size limit keeps the first 1024 bytes" \
    cmp -s out.txt <(head -c 1024 expected.txt)
check "size limit is reported" grep -qx "$message" err.txt

timeout 30 gdb -q -batch -ex 'catch syscall write' -ex 'run > out.txt 2> err.txt' \
    -ex 'set $rdx = 1000' -ex 'delete' -ex 'continue' ./emit > /dev/null 2>&1
check "short write is completed" cmp -s expected.txt out.txt

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
```

Every run has a time limit. A broken loop does not usually crash; it runs
forever, and a test without a limit hangs with it. `grep -qx` requires the
whole line to match the message, so a message with a typo or without its
newline fails. `cmp -s out.txt <(head -c 1024 expected.txt)` compares the
output with the first 1024 expected bytes; `<(...)` is Bash process
substitution, which is why the script runs under Bash rather than `sh`.

The closed-output case closes the descriptor inside a shell that `timeout`
starts, not on the `timeout` command itself. Some versions of `timeout`
reopen a closed standard output on `/dev/null` before starting the program,
which would make the case pass without testing anything. A test is only
evidence if it creates the condition it claims to; when a failure case
unexpectedly passes, trace it.

The `Makefile` from Chapter 3 needs only a new target and a test command:

```make
AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

emit: emit.o
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: emit
	bash test.sh

clean:
	rm -f emit *.o expected.txt

.PHONY: test clean
```

`make test` prints one line per check, eleven `ok` lines for this
implementation, and fails if any check fails.

Check that the tests can fail. Each common mistake below breaks a specific
group of checks:

| Change to `emit.asm` | Checks that fail |
| --- | --- |
| Delete `add rbx, rax` | short write is completed |
| Delete `js .write_failed` | all six exit-status and report checks for failures |
| Write the error message to `STDOUT` | the three “is reported” checks |

Without the `js`, a negative result is added to the address and subtracted
from the remainder, and the loop never ends; the time limits turn that hang
into a failed check. A test suite that still passes after you break the
program on purpose is not testing that part of it.

## 5.6 Decide what the program does not handle

A specification should also say what the program leaves alone, so that a
reviewer can tell a deliberate omission from an oversight. Three cases
remain outside `emit`'s specification.

If standard output is a pipe and the reader exits early, as in
`./emit | head -n 1`, the next `write` to the pipe raises `SIGPIPE`. By
default that signal ends the program with status 141, 128 plus 13. Most Unix
tools accept this behavior: the reader no longer wants the output. `emit`
does too. A program that ignored `SIGPIPE` would instead see `write` fail
with `EPIPE` and take its error path. Whether this happens in a particular
run depends on timing, because a 2816-byte message usually fits into the
pipe before the reader exits.

A blocking `write` can be interrupted by a signal before it transfers any
data, returning `EINTR`. That matters in programs that install signal
handlers. `emit` installs none, and treats any error as final.

A failure of the error message itself is ignored, as the specification
says. The exit status still reports the failure.

Write such decisions into the specification you give the agent. Otherwise
an agent may add handling you did not ask for, or a reviewer may ask for it
later without knowing it was considered.

## 5.7 Review the agent's version

An agent given the specification in Section 5.1 can produce a program much
like the one in Section 5.4, but the details vary, and the details are where
loops like this go wrong. Read its version with these questions:

- Which registers hold the address and the remaining count, and do they
  survive `syscall`?
- Is the result tested for a negative value before it is used as a count?
- Does the loop advance the address and reduce the count by the same
  returned value?
- Does every path end in an `exit` with the specified status?
- Does the error message go to file descriptor 2, with the exact text?
- Do the flags tested by each conditional jump come from the instruction
  you think they come from?

Then run `make test` and read the results rather than the summary. If the
agent also changed `test.sh`, review that change separately: a test that was
weakened to pass is a different problem from a program that was fixed.
Confirm each fix by breaking the program as in Section 5.5 and watching the
matching check fail.

The loop in this chapter used `test`, `add`, `sub`, and three conditional
jumps. The next chapter looks at arithmetic and comparisons more closely:
signed and unsigned values, the flags each instruction sets, and the
control flow built on them. With those, a program can compute what it
writes rather than store it, starting with turning a number into decimal
text.
