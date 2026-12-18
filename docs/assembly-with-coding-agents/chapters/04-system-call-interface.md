# Chapter 4: The x86-64 Linux system-call interface

Every program so far has ended with a system call, and the first one wrote
its output with another. Those calls followed a recipe: a number in `eax`,
arguments in `rdi`, `rsi`, and `rdx`, then `syscall`. This chapter replaces
the recipe with the rules behind it: where the numbers come from, which
registers carry arguments and results, which registers the kernel changes,
and how a failed call reports its error. Those rules decide whether an
agent's system-call code is correct, and you can check each of them on your
own machine.

## 4.1 A system call asks the kernel to act

Your program runs in user mode. It can compute with registers and memory it
owns, but it cannot write to a terminal, open a file, or end its own process
directly. For those, it asks the kernel. The `syscall` instruction switches
the processor into the kernel, which reads the request from registers,
performs it, puts a result in a register, and returns to the instruction
after `syscall`.

A system call is not a function call. There is no `call` instruction, no
return address on your stack, and no C library involved. The programs in
this book link no C runtime, so the kernel interface is the only way they
can interact with anything outside their own memory. The C library's
`write` function is a wrapper around the system call of the same name;
Chapter 9 shows how the two differ.

## 4.2 Find the number and the arguments

The kernel identifies each system call by a number. On x86-64 Linux, the
numbers are listed in the kernel header `unistd_64.h`. Its location depends
on the distribution: on Debian and Ubuntu it is
`/usr/include/x86_64-linux-gnu/asm/unistd_64.h`, and on many other
distributions `/usr/include/asm/unistd_64.h`. Search it for the calls used
so far:

```sh
grep -E '__NR_(write|exit|exit_group) ' /usr/include/x86_64-linux-gnu/asm/unistd_64.h
```

```text
#define __NR_write 1
#define __NR_exit 60
#define __NR_exit_group 231
```

The meaning of the arguments comes from the manual page in section 2, which
documents system calls. `man 2 write` declares the call like this; recent
versions of the manual put an extra `size_t count;` in front of the
parameter list, which you can ignore:

```text
ssize_t write(int fd, const void buf[count], size_t count);
```

The arguments are, in order, a file descriptor, the address of the bytes to
write, and how many bytes to write. The manual describes the C library
wrapper, so some details differ from the raw call, notably how errors are
reported (Section 4.4), but the order and meaning of the arguments are the
same.

Linux also has `exit_group`, number 231. `exit` ends the calling thread, and
`exit_group` ends every thread in the process. The C library's `_exit` uses
`exit_group`. For the single-threaded programs in this book the two behave
the same, and the examples keep using `exit`.

Give the numbers names instead of repeating them. NASM's `equ` defines a
constant at assembly time:

```nasm
SYS_WRITE equ 1
SYS_EXIT  equ 60
```

`mov eax, SYS_WRITE` produces the same machine code as `mov eax, 1`, but a
reviewer can check the name against the header instead of remembering what
the number means. When you ask an agent for system-call code, ask it to name
each number the same way and to say which table it came from.

## 4.3 Which registers carry what

The register assignments for x86-64 are listed in the table under
“Architecture calling conventions” in `man 2 syscall`, and in the appendix on
Linux kernel conventions in the System V AMD64 ABI:

| Purpose | Register |
| --- | --- |
| System-call number | `rax` |
| Arguments 1 to 6 | `rdi`, `rsi`, `rdx`, `r10`, `r8`, `r9` |
| Result | `rax` |
| Changed by the call | `rcx`, `r11` |

A system call takes at most six arguments, all in registers; none are passed
on the stack. The fourth argument goes in `r10`. Ordinary functions under
the System V AMD64 ABI receive their fourth argument in `rcx` instead, and
this one difference is a common source of bugs when code moves between
function calls and system calls. Chapter 7 covers the function-calling
convention in full.

All other registers keep their values across the call. Sections 4.4 and 4.6
show the two parts of the table that matter most in practice: the result in
`rax`, and the registers that the call changes.

## 4.4 Results and errors come back in `rax`

Chapter 1's program does not check whether `write` succeeded. Run it with
standard output closed and see what happens:

```sh
./hello >&-
printf 'exit status: %s\n' "$?"
```

`>&-` tells the shell to start the program with file descriptor 1 closed.
Nothing is printed and the status is zero: the program reports success even
though it wrote nothing.

The raw system call returns its result in `rax`. On success, `write` returns
the number of bytes written. On failure, the kernel returns a negative
number: the error number, negated. The ABI appendix specifies that a value
from −4095 to −1 indicates an error. The error numbers are defined in kernel
headers such as `/usr/include/asm-generic/errno-base.h`, where `EBADF`, “bad
file number,” is 9.

The C library hides this convention. Its `write` wrapper returns −1 and
stores the positive error number in the variable `errno`, which is why the
manual page describes errors that way. Without a C library, there is no
`errno`; the negative value in `rax` is the whole report.

This version of the program checks the result. On failure, it exits with the
error number as its status:

```nasm
SYS_WRITE equ 1
SYS_EXIT  equ 60

global _start

section .rodata
message:     db "Hello, world!", 10
message_len: equ $ - message

section .text
_start:
    mov eax, SYS_WRITE
    mov edi, 1                  ; standard output
    lea rsi, [rel message]
    mov edx, message_len
    syscall

    test rax, rax               ; negative result: the call failed
    js .failed

    mov eax, SYS_EXIT
    xor edi, edi
    syscall

.failed:
    neg rax                     ; -9 becomes 9
    mov edi, eax                ; exit status: the error number
    mov eax, SYS_EXIT
    syscall
```

`test rax, rax` sets the flags from `rax` without changing it, and `js`
(jump if sign) branches when the result is negative. For `write`, a
successful result is a byte count and is never negative, so the sign is
enough to tell success from failure. Other system calls can return large
values on success, so the general check is for the range −4095 to −1.

`neg` turns the negative error into a positive number. The exit status holds
only the low eight bits of `edi`, which is enough for error numbers like 9.
Save the program as `checked.asm`, build it as in Chapter 3, and run it both
ways:

```sh
./checked
printf 'exit status: %s\n' "$?"
./checked >&-
printf 'exit status: %s\n' "$?"
```

The first run prints the message and reports status zero. The second prints
nothing and reports status 9: the failure is now visible to whoever runs the
program. A short write, which returns a positive count smaller than the
request, still goes unnoticed. Chapter 5 handles it.

## 4.5 Watch the calls with `strace`

`strace` runs a program and prints each system call it makes, with its
arguments and result. It shows what the program asked the kernel to do,
independent of what the source or an agent's explanation says it does:

```sh
strace ./checked >&-
```

```text
execve("./checked", ["./checked"], 0x7ffea9631120 /* 124 vars */) = 0
write(1, "Hello, world!\n", 14)         = -1 EBADF (Bad file descriptor)
exit(9)                                 = ?
+++ exited with 9 +++
```

The first line is the call that starts the program, and the addresses in it
will differ on your machine. The `write` line shows the file
descriptor, the bytes, and the count that the program passed in `rdi`,
`rsi`, and `rdx`, followed by the result. `strace` displays the result in
the C library's style, as −1 with the error name, but the program received
−9 in `rax`. The `exit` line has no result because the call does not return.

`strace` writes to standard error, so its output can mix with the program's
own output on a terminal. Send one of them elsewhere, as above, or write the
trace to a file with `strace -o trace.txt ./checked`. To show only some
calls, name them with `-e trace=write`.

A trace is useful evidence to give an agent. If a program behaves
unexpectedly, the trace shows whether the problem is in the system calls,
such as a wrong length or file descriptor, or in the computation before
them.

## 4.6 The kernel changes `rcx` and `r11`

The `syscall` instruction itself saves the address of the next instruction
in `rcx` and the flags register in `r11`; the processor uses them to return
from the kernel. A value you left in either register before the call is
gone afterward.

That makes `rcx` a poor loop counter around a system call, although it is a
natural choice for one. This program is meant to write three lines:

```nasm
SYS_WRITE equ 1
SYS_EXIT  equ 60

global _start

section .rodata
line:     db "line", 10
line_len: equ $ - line

section .text
_start:
    mov ecx, 3                  ; number of lines to write

.next:
    mov eax, SYS_WRITE
    mov edi, 1
    lea rsi, [rel line]
    mov edx, line_len
    syscall

    dec ecx
    jnz .next

    mov eax, SYS_EXIT
    xor edi, edi
    syscall
```

Save it as `lines.asm`, build it, and run it through `head`, which stops
reading after five lines:

```sh
./lines | head -n 5
```

Five lines appear, not three. Without `head`, the program would not stop on
its own; if you run it directly, press Ctrl+C. Here it ends only because the
next `write` to the closed pipe kills it.

GDB shows why. Chapter 12 covers it properly; for now, one command starts
the program, executes the first six instructions, through the first
`syscall`, and prints three registers:

```sh
gdb -q -batch -ex 'break _start' -ex run -ex 'stepi 6' \
    -ex 'info registers rcx r11 rip' ./lines
```

Among other messages, GDB prints:

```text
rcx            0x40101d            4198429
r11            0x302               770
rip            0x40101d            0x40101d <_start.next+24>
```

After the call, `rcx` holds the same value as `rip`: the address of the
instruction after `syscall`. `r11` holds the flags. Each `dec ecx` then
starts from that address rather than from the count, so the counter never
reaches zero.

The fix is to keep the counter in a register that the call does not change.
Replace `ecx` with `ebx` in both `mov ecx, 3` and `dec ecx`, and the program
writes three lines and exits. `rbx` is also preserved across ordinary
function calls under the System V ABI, which makes it a good habit for
values that must survive any kind of call.

A test for this program needs a time limit. A test that waits for the
program to finish waits forever on the broken version.

## 4.7 The 32-bit interface is a different interface

Linux also offers the older 32-bit system-call interface through the
instruction `int 0x80`. It uses a different number table and different
registers: in the 32-bit table, 4 is `write` and 1 is `exit`, and the
arguments go in `ebx`, `ecx`, and `edx`. Agents trained on decades of
32-bit examples sometimes produce this interface in 64-bit code, or mix the
two.

The mixture can appear to work. A 64-bit program that writes Chapter 1's
message with `int 0x80` prints it correctly, because the message's address
is small enough to fit in 32 bits. `strace` gives the mistake away:

```text
[ Process PID=84697 runs in 32 bit mode. ]
```

Pass an address on the stack instead, which needs all 64 bits, and the same
call fails with `EFAULT`, “bad address”: the 32-bit interface sees only the
low 32 bits of each argument. Some kernels are also built or configured
without the 32-bit interface, and there it does not work at all. In 64-bit
code, `int 0x80` is a review finding, even when the program's output looks
right.

## 4.8 Test and review system-call code

Extend Chapter 3's `Makefile` to build both programs and check their
behavior:

```make
AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

PROGRAMS := checked lines

all: $(PROGRAMS)

$(PROGRAMS): %: %.o
	$(LD) $(LDFLAGS) -o $@ $<

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: all
	./checked > /dev/null
	./checked >&-; test $$? -eq 9
	test "$$(timeout 5 ./lines)" = "$$(printf 'line\nline\nline')"

clean:
	rm -f $(PROGRAMS) *.o

.PHONY: all test clean
```

The rule `$(PROGRAMS): %: %.o` links each program from the object file of
the same name. In the recipes, `$$` passes a single `$` to the shell. The
three test lines check the success case, the error case with standard
output closed, and the exact output of `lines`. `timeout 5` stops `lines`
after five seconds if it loops; the comparison then fails instead of
hanging. Run `make test` with the `rcx` version of `lines.asm` and the build
fails at line 19 after five seconds. Remove the `test` and `js` from
`checked.asm` and it fails at line 18.

When an agent writes or changes system-call code, review it against the
rules in this chapter:

- Each number comes from the 64-bit table and has a name.
- Arguments are in `rdi`, `rsi`, `rdx`, `r10`, `r8`, and `r9`, in the order
  the manual page gives, with `r10`, not `rcx`, for the fourth.
- No value the program still needs is in `rcx` or `r11` across a `syscall`.
- The result in `rax` is checked, or the specification explicitly says the
  failure can be ignored.
- The code uses `syscall`, not `int 0x80`.

A request that asks for this evidence makes the review faster:

> Add a system call that closes standard input before the program exits.
> Name the system-call number and say which header defines it. For each
> argument, give the register and its value. List the registers whose values
> the program still needs after the call and confirm that none of them is
> `rcx` or `r11`. Check the result and exit with the error number on
> failure. Run `make test` and show the `strace -e trace=close` output.

Then compare the answer with the header, the manual page, and the trace. If
the agent says a register is safe across the call, the table in Section 4.3
tells you whether that is true.

The next chapter uses these rules to write a first complete program:
output that handles short writes, error messages on standard error, and
exit statuses that tell the caller what went wrong.
