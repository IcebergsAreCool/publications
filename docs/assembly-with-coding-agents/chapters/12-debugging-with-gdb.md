# Chapter 12: Debugging with GDB and reading failures

A failing test says that something is wrong and, if it was written well,
where the difference first appeared. It does not say why. In assembly, the
why is almost always a fact about machine state: a register holding a value
it should not, a flag set by the wrong instruction, an address one byte too
far. GDB shows that state directly. This chapter takes two failures from
Chapter 11's list of mistakes, a wrong result and a crash, and follows each
from the test report to the instruction responsible. GDB has appeared in
earlier chapters as a one-line tool; here it becomes the main instrument.

## 12.1 Start from the failure report

Before opening a debugger, read what the failure already says. Suppose an
agent's version of `count_buffer` makes `make test` print this:

```text
FAIL  example: word split across calls
      got : lines 0, words 2, bytes 2, in_word 1
      want: lines 0, words 1, bytes 2, in_word 1
FAIL  example: empty call keeps in_word
      got : lines 0, words 1, bytes 1, in_word 0
      want: lines 0, words 1, bytes 1, in_word 1
FAIL  random trial 0: length 279, piece at 274, 0 bytes
      got : lines 13, words 51, bytes 274, in_word 0
      want: lines 13, words 51, bytes 274, in_word 1
```

The three reports agree. Every single-call example passes; only the cases
that depend on state from an earlier call fail. The random trial failed on
a call with zero bytes, after which `in_word` was 0 instead of 1. A call
with no bytes cannot change `in_word` legitimately, so the function must be
discarding the value it was given. That is already a hypothesis. GDB's job
is to confirm it and point to the instruction.

Write the hypothesis down before debugging, and give it to the agent in the
same form. “The function ignores the incoming `in_word`” is a statement an
experiment can confirm or refute; “the word count is wrong” is not.

## 12.2 Build for debugging

NASM can include debugging information that maps addresses to source lines:
`-g` turns it on, and `-F dwarf` selects the DWARF format that GDB reads.
For the C harness, `-g` does the same, and `-O0` keeps the compiled code in
the order of the source. The debugging information does not change NASM's
instructions, so the program under the debugger is the program that failed.

The code for this chapter has a `Makefile` with those flags and a variable,
`COUNT`, that selects which implementation of `count_buffer` to link:

```make
AS      := nasm
ASFLAGS := -f elf64 -Werror -g -F dwarf
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -g -O0
LDFLAGS := -Wl,--fatal-warnings

# The implementation to test: make COUNT=count_bug_state.asm
COUNT   ?= count.asm

test_count: test_count.o reference.o count.o abi_check.o
	$(CC) $(LDFLAGS) -o $@ $^

count.o: $(COUNT) .count-source
	$(AS) $(ASFLAGS) -o $@ $<

# Rebuild count.o whenever COUNT names a different file.
.count-source: FORCE
	@echo '$(COUNT)' | cmp -s - $@ || echo '$(COUNT)' > $@

abi_check.o: abi_check.asm
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: test_count
	timeout 60 ./test_count

debug-state: test_count
	gdb -q -batch -x session1.gdb ./test_count
	gdb -q -batch -x session2.gdb ./test_count

debug-bounds: test_count
	gdb -q -batch -x session3.gdb ./test_count

clean:
	rm -f test_count *.o .count-source

.PHONY: test debug-state debug-bounds clean FORCE
```

`count_bug_state.asm` and `count_bug_bounds.asm` are the two broken versions
this chapter debugs. The `.count-source` file records which implementation
was last assembled, so that changing `COUNT` reassembles `count.o` even
though no file's timestamp changed. `make test COUNT=count_bug_state.asm`
reproduces the report in Section 12.1.

## 12.3 GDB commands for assembly

A small set of commands covers most assembly debugging:

| Command | Effect |
| --- | --- |
| `break count_buffer` | stop when execution reaches a symbol |
| `break count_buffer if $rdx == 0` | stop only when a condition holds |
| `run`, `continue` | start the program; resume after a stop |
| `stepi`, `nexti` | execute one instruction; `nexti` does not enter calls |
| `step`, `next` | execute one source line, with debugging information |
| `finish` | run until the current function returns |
| `info registers rax rsi` | show registers |
| `print/x $rax` | evaluate an expression, here in hexadecimal |
| `x/4gx $rdi` | examine memory: four giant (eight-byte) words in hexadecimal |
| `x/s $rsi`, `x/16xb $rsi` | examine memory as a string, or as 16 bytes |
| `x/i $pc` | show the instruction at the program counter |
| `display/x $r10` | print an expression after every step |
| `backtrace` | list the calls that led here |
| `watch -l *(long *)($rdi + 8)` | stop when a memory location changes |
| `set disassembly-flavor intel` | show instructions in the syntax used in this book |

`$rax`, `$rsp`, `$pc`, and the other register names are GDB variables that
hold the registers of the stopped program. GDB treats some of them as
pointers, which is why earlier chapters cast `$rsp` to `long` before doing
arithmetic on it. In a condition, `*(long *)($rdi + 24)` reads the eight
bytes at `rdi + 24`: the `in_word` field of the structure.

`gdb -tui`, or the command `layout asm` followed by `layout regs`, shows the
disassembly and the registers in windows that update as you step. It is
convenient for exploring. For evidence, prefer the batch form used in this
chapter: a command file run with `gdb -q -batch -x file`, whose output can
be saved, repeated, and handed to an agent.

## 12.4 Case 1: a wrong result

The hypothesis is that `count_buffer` ignores the incoming `in_word`. The
interesting call is one where `in_word` arrives as 1 and the buffer is
empty. A conditional breakpoint stops exactly there. Save these commands as
`session1.gdb`:

```text
set debuginfod enabled off
break count_buffer if $rdx == 0 && *(long *)($rdi + 24) == 1
run
x/4gx $rdi
set $counts = $rdi
finish
x/4gx $counts
```

The first line stops GDB from offering to download debugging information
for system libraries. The breakpoint condition reads two arguments: the
length in `rdx` and the `in_word` field through `rdi`. `x/4gx` prints the
four fields of the structure before the call; `set $counts` saves its
address in a GDB variable, because `rdi` may change before the function
returns; `finish` runs until the function returns, and the last line prints
the structure again. Run it with `make debug-state
COUNT=count_bug_state.asm`, or directly:

```sh
gdb -q -batch -x session1.gdb ./test_count
```

Among the harness's output and GDB's startup messages, the session
prints:

```text
Breakpoint 1, count_buffer () at count.asm:12
12	    mov r8, [rdi]               ; r8  = lines
0x7fffffffcc90:	0x0000000000000000	0x0000000000000001
0x7fffffffcca0:	0x0000000000000001	0x0000000000000001
count_buffer_checked () at abi_check.asm:53
53	    xor eax, eax
0x7fffffffcc90:	0x0000000000000000	0x0000000000000001
0x7fffffffcca0:	0x0000000000000001	0x0000000000000000
```

Each memory line shows an address and two fields. Before the call, the
structure holds `lines` 0, `words` 1, `bytes` 1, `in_word` 1: the state after
the example's first buffer, `x`. After a call with zero bytes, `in_word` is
0. The hypothesis is confirmed. The addresses on your machine will differ;
the field values will not.

To find the instruction, step through the function and watch the register
that holds `in_word`. Save this as `session2.gdb`:

```text
set debuginfod enabled off
break count_buffer if $rdx == 0 && *(long *)($rdi + 24) == 1
run
display/x $r10
next
next
next
```

Because NASM included line information, `next` executes one source line,
and each stop shows the line about to run and the value of `r10`:

```text
Breakpoint 1, count_buffer () at count.asm:12
12	    mov r8, [rdi]               ; r8  = lines
13	    mov r9, [rdi + 8]           ; r9  = words
1: /x $r10 = 0x1
14	    xor r10d, r10d              ; r10 = in_word, 0 or 1
1: /x $r10 = 0x1
15	    add [rdi + 16], rdx         ; bytes += length
1: /x $r10 = 0x0
```

Line 14 sets `r10` to zero regardless of the structure. The comment says
`r10` holds `in_word`, and the instruction does not load it. The value 1
that `r10` held before line 14 was left over from earlier code and means
nothing. The fix is the instruction in Chapter 11's version:
`mov r10, [rdi + 24]`.

The bug was visible in the source all along, next to a comment that
contradicted it. The debugger's contribution was to turn “somewhere in this
function” into “this line,” with evidence that the line is the cause.

## 12.5 Case 2: a crash

`make test COUNT=count_bug_bounds.asm` fails several examples and the
random test, then ends with a segmentation fault after this line:

```text
..    guard pages: a crash here means a read outside the buffer
```

The harness printed that line so that a crash would have a meaning. Run the
program under GDB to see the machine state at the moment of the fault. Save
this as `session3.gdb`:

```text
set debuginfod enabled off
set disassembly-flavor intel
run
x/i $pc
info registers rsi r11 rdx
print $_siginfo._sifields._sigfault.si_addr
backtrace
```

When the program receives a signal, GDB stops before the signal's default
action ends it, and the remaining commands run in that state:

```text
Program received signal SIGSEGV, Segmentation fault.
count_buffer.next_byte () at count.asm:21
21	    movzx eax, byte [rsi]
=> 0x555555555af8 <count_buffer.next_byte+5>:	movzx  eax,BYTE PTR [rsi]
rsi            0x7ffff7fb5000      140737353830400
r11            0x7ffff7fb5000      140737353830400
rdx            0x0                 0
$1 = (void *) 0x7ffff7fb5000
#0  count_buffer.next_byte () at count.asm:21
#1  0x0000555555555b96 in count_buffer_checked () at abi_check.asm:51
#2  0x0000555555555225 in count (counts=0x7fffffffcc70, buffer=0x7ffff7fb5000, length=0) at test_count.c:26
#3  0x00005555555558c0 in run_guard_pages () at test_count.c:167
#4  0x00005555555559b5 in main () at test_count.c:186
```

Read the evidence in order. The faulting instruction is the byte load at
line 21. `$_siginfo` holds the kernel's description of the signal, and its
`si_addr` field is the address the program tried to access: the same value
as `rsi`. The backtrace shows the call: `length=0`, with the buffer at the
start of the guard page, the first call in the guard-page loop. And `rsi`
equals `r11`, the end of the buffer. With a length of zero, the start and
the end are the same address, so the loop should have stopped before
reading anything.

The loop's exit test is the two lines before the load:

```nasm
.next_byte:
    cmp rsi, r11
    ja .done
```

`ja` exits only when `rsi` is above `r11`. When they are equal, it falls
through and reads the byte at the end address, which belongs to the next
object in memory, here the guard page. The correct test is `jae`. The same
mistake made every call read one byte too many, which is why examples
failed before the crash: the extra byte was usually the zero after a C
string literal, a word byte.

The backtrace is reliable here because the harness was compiled with
debugging information and the assembly functions make no stack frame that
could confuse GDB. In code that moves `rsp` in unusual ways, a backtrace
through assembly can be wrong or incomplete; the frame pointer convention
from Chapter 7 helps.

## 12.6 Read failures without a debugger

A debugger is not always at hand: the failure happened on a build server,
or in a run you cannot repeat. Several other sources describe what happened.

The exit status says how a program ended. A status above 128 means a signal
ended it, and subtracting 128 gives the signal number:

| Status | Signal | Usual cause |
| --- | --- | --- |
| 124 | none | `timeout` stopped the program |
| 132 | `SIGILL` (4) | execution reached bytes that are not a valid instruction |
| 134 | `SIGABRT` (6) | a C library check failed and called `abort` |
| 135 | `SIGBUS` (7) | access to a page of a memory-mapped file beyond the file's end |
| 136 | `SIGFPE` (8) | division by zero or a quotient too large (Chapter 6) |
| 139 | `SIGSEGV` (11) | access to an unmapped or forbidden address (Chapters 3, 7, 9) |
| 141 | `SIGPIPE` (13) | a write to a pipe with no reader (Chapter 5) |

`strace` shows the system calls leading up to a failure, as in Chapter 4,
and prints the signal with its address when the program receives one.

On many systems, the kernel logs each segmentation fault with the
instruction address and the faulting address; `dmesg` or `journalctl -k`
shows these lines if you have permission to read the kernel log. A *core
dump*, a file holding the process's memory at the moment of the crash, can
be loaded into GDB later with `gdb ./program core`. Whether a core dump is
written, and where, depends on `ulimit -c` and on the system's
configuration in `/proc/sys/kernel/core_pattern`, which often hands crashes
to a service such as `systemd-coredump` or Apport instead. For the
deterministic tests in this book, rerunning under GDB is simpler than
recovering a core dump.

## 12.7 Give the agent the debugger's evidence

An agent asked to “fix the failing test” without evidence will often change
something plausible and rerun the tests, and the change may hide the
failure without removing its cause. Give it the evidence and ask for
reasoning before a fix:

> `make test COUNT=count_bug_bounds.asm` crashes in the guard-page test. The
> GDB session from `session3.gdb` is below. Explain, from the registers and
> the backtrace, which instruction accessed which address and why the loop
> reached it. State the smallest change that fixes the cause. Do not change
> `test_count.c`. After the change, run `make test` and the GDB session
> again, and show both outputs.

The final instruction matters: the evidence that the fix worked is the same
evidence that showed the failure, now showing its absence. A crash that
merely moves elsewhere is not fixed.

When you review a fix that came from a debugging session, check:

- Does the explanation account for every value in the evidence, such as
  why `rsi` equals `r11`, or why `in_word` changed on an empty call?
- Does the fix change the instruction the evidence points to, or something
  else?
- Do all the tests pass afterwards, including those that failed before the
  one being debugged?
- Was any test, timeout, or check changed to make the failure disappear?
- Is there a test that would have caught this mistake on its own, and if
  not, should one be added?

The two bugs in this chapter were deliberate and isolated. Code an agent
delivers can contain several problems at once, some of which no test has
caught yet. The next chapter reviews such code directly, for correctness
and for safety.
