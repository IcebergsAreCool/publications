# Chapter 7: Functions, the System V AMD64 ABI, and stack discipline

Chapter 6's conversion code lives inside the loop that uses it. To use it
elsewhere, you would copy it, and every copy would need its own review. A
function lets one reviewed copy serve every caller, but only if the caller
and the function agree on where arguments go, where the result comes back,
and which registers survive the call. On x86-64 Linux, that agreement is the
System V AMD64 ABI. This chapter turns the conversion and the `write` loop
into functions that follow it, shows the stack rules that make calls safe,
and shows what happens when a function breaks them.

## 7.1 `call` and `ret`

`call target` pushes the address of the next instruction onto the stack and
jumps to `target`. `ret` pops that address and jumps to it. Nothing else is
automatic: the processor does not save registers, create local variables,
or check that the stack pointer is back where it was. If a function returns
with `rsp` pointing anywhere other than the return address, `ret` jumps to
whatever eight bytes are there.

Everything else about a call is convention. Assembly code that calls only
itself could use any convention it likes. Code that will be called by C, call
C, or be reused by other people should use the standard one.

## 7.2 The calling convention

The System V AMD64 ABI defines how integer and pointer values pass between
functions:

| Purpose | Registers |
| --- | --- |
| Arguments 1 to 6 | `rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9` |
| Further arguments | on the stack, pushed by the caller |
| Return value | `rax` (and `rdx` for a second 64-bit half) |
| Callee-saved: the function must restore them | `rbx`, `rbp`, `r12`, `r13`, `r14`, `r15`, and `rsp` |
| Caller-saved: the function may change them | `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8`, `r9`, `r10`, `r11` |

Compare the argument registers with the system-call table in Chapter 4. The
first three agree. The fourth is `rcx` for a function and `r10` for a system
call, because `syscall` destroys `rcx`.

*Callee-saved* registers are a promise from the function to its caller: when
the function returns, they hold the values they had when it was called. A
function that wants to use `rbx` must save it first, usually with `push`,
and restore it before returning. *Caller-saved* registers carry no promise.
A caller that needs a value in `rcx` after a call must save it itself, or
better, keep it in a callee-saved register. That is why Chapter 6 kept its
loop state in `r12` and `r13`: the same choice that survives a system call
also survives a function call.

The ABI also requires the direction flag, which controls string
instructions, to be clear on entry to and return from every function.
Chapter 8 uses those instructions.

## 7.3 Stack alignment

The ABI requires `rsp` to be a multiple of 16 at every `call` instruction.
Because `call` pushes an eight-byte return address, a function therefore
starts with `rsp` eight bytes past a multiple of 16. Before it calls another
function, it must adjust `rsp` by eight more, plus any multiple of 16.

At `_start`, the kernel leaves `rsp` aligned to 16, so the program can
`call` directly. Inside a function, a single `push` restores alignment, and
so does `sub rsp, 8`, or `push` followed by `sub rsp` of a multiple of 16.
Count every `push`, `pop`, and change to `rsp` on the path from entry to each
`call`.

Misalignment usually does no immediate harm in hand-written code. It
matters because compiled code relies on it: compilers use instructions that
require 16-byte-aligned memory for local variables, and a misaligned call
into such code crashes, often far from the mistake. Chapter 9 shows this
with a call into the C library.

Below `rsp`, the ABI reserves 128 bytes, the *red zone*, which signal
handlers and the kernel will not overwrite. A function that calls nothing
may store temporary data there without moving `rsp`. The examples in this
book do not rely on it.

## 7.4 Document each function's contract

Before writing a function, write down its contract in a comment: the inputs,
the outputs, which registers it changes, and how much stack it uses. The
comment is the specification a caller and a reviewer check against, and it
is the first thing to give an agent asked to use or change the function.

The constants that several files need move into an include file,
`linux.inc`:

```nasm
; Linux x86-64 constants used by the examples.

SYS_WRITE equ 1
SYS_EXIT  equ 60

STDIN  equ 0
STDOUT equ 1
STDERR equ 2

EIO equ 5
```

`%include "linux.inc"` inserts the file's text where the directive appears,
before assembly.

The first function writes a whole buffer. It is Chapter 5's loop, with its
state in the argument registers and its result in `rax`. Save it as
`io.asm`:

```nasm
%include "linux.inc"

global write_all

section .text

; write_all: write a whole buffer to a file descriptor.
;   in:  edi = file descriptor, rsi = buffer address, rdx = length
;   out: rax = 0 on success, or a negative error number
;   A write that makes no progress is reported as -EIO.
;   Changes: rax, rcx, rdx, rsi, r11. Uses no stack beyond the return address.
write_all:
.again:
    test rdx, rdx
    jz .success                 ; nothing (left) to write
    mov eax, SYS_WRITE
    syscall                     ; keeps rdi, rsi, rdx; changes rcx, r11
    test rax, rax
    js .done                    ; negative: return the error number
    jz .no_progress
    add rsi, rax
    sub rdx, rax
    jmp .again

.success:
    xor eax, eax
    ret

.no_progress:
    mov rax, -EIO
.done:
    ret
```

The arguments are already where `write` needs them: the descriptor in
`rdi`, the address in `rsi`, the count in `rdx`. The kernel preserves those
registers, so the loop advances `rsi` and `rdx` directly. Every register the
function changes is caller-saved, so it saves nothing. Testing the length at
the top makes a zero-length call return success without a system call.

## 7.5 A leaf function and a function with a stack frame

`format_i64` is Chapter 6's conversion, made independent of any particular
buffer: the caller passes the address just past the end of the output area,
and the function returns the address of the first character. `print_i64`
combines it with `write_all`. Save both in `format.asm`:

```nasm
global format_i64
global print_i64

extern write_all

section .text

; format_i64: format a signed integer as decimal text.
;   in:  rdi = value, rsi = address just past the end of the output area,
;        which must have at least 20 bytes before it
;   out: rax = address of the first character; the text ends at rsi
;   Changes: rax, rcx, rdx, r8. Uses no stack beyond the return address.
format_i64:
    mov rax, rdi
    mov r8, rsi                 ; r8 = position of the next digit
    test rax, rax
    jns .convert
    neg rax                     ; unsigned magnitude, also for INT64_MIN

.convert:
    mov ecx, 10
.next_digit:
    xor edx, edx
    div rcx
    add dl, '0'
    dec r8
    mov [r8], dl
    test rax, rax
    jnz .next_digit

    test rdi, rdi
    jns .done
    dec r8
    mov byte [r8], '-'
.done:
    mov rax, r8
    ret

; print_i64: write a signed integer and a newline to a file descriptor.
;   in:  edi = file descriptor, rsi = value
;   out: rax = 0 on success, or a negative error number (see write_all)
;   Changes: the caller-saved registers. Uses 48 bytes of stack.
print_i64:
    push rbx                    ; rbx is callee-saved; this also aligns rsp
    sub rsp, 32                 ; local buffer at [rsp] to [rsp + 31]
    mov ebx, edi                ; keep the descriptor across the call

    mov byte [rsp + 31], 10     ; newline in the last byte
    mov rdi, rsi
    lea rsi, [rsp + 31]         ; digits end just before the newline
    call format_i64

    mov edi, ebx
    mov rsi, rax                ; first character
    lea rdx, [rsp + 32]
    sub rdx, rax                ; length, including the newline
    call write_all

    add rsp, 32
    pop rbx
    ret
```

`format_i64` is a *leaf* function: it calls nothing. It uses only
caller-saved registers, so it needs no stack at all. It still writes
memory, so its contract states how much room the caller must provide: up to
20 bytes, for a sign and 19 digits.

`print_i64` calls two functions, so it needs a *stack frame*. Its buffer is
a local variable: `sub rsp, 32` reserves 32 bytes below the saved `rbx`,
and the function addresses them relative to `rsp`. The file descriptor must
survive the call to `format_i64`, which may change every caller-saved
register, so it moves into `rbx`, after `rbx`'s own value is saved with
`push`.

Count the alignment. At entry, `rsp` is eight past a multiple of 16. `push
rbx` subtracts eight, making it a multiple of 16, and `sub rsp, 32` keeps it
one. Both calls therefore happen with the alignment the ABI requires. On the
way out, `add rsp, 32` and `pop rbx` undo the two adjustments in reverse
order, so `ret` finds the return address.

The frame looks like this, from higher to lower addresses:

| Address | Contents |
| --- | --- |
| `rsp + 40` | return address into the caller |
| `rsp + 32` | saved `rbx` |
| `rsp + 31` | newline |
| `rsp + 11` to `rsp + 30` | room for up to 20 characters |
| `rsp` to `rsp + 10` | unused |

Many functions also save `rbp` and point it at their frame, with `push rbp`
and `mov rbp, rsp`. A frame pointer makes debugger backtraces more reliable
and gives locals fixed offsets even when `rsp` moves. The ABI does not
require it, and these small functions do not need it.

## 7.6 The caller

The main program now walks the table and calls `print_i64` for each value.
Save it as `numbers.asm`:

```nasm
%include "linux.inc"

EXIT_OK           equ 0
EXIT_OUTPUT_ERROR equ 1

global _start

extern print_i64
extern write_all

section .rodata
values:
    dq 0, 7, -7, 10, 1000000007, -1
    dq 9223372036854775807, -9223372036854775808
values_end:

error_text: db "numbers: cannot write to standard output", 10
error_len:  equ $ - error_text

section .text
_start:
    lea r12, [rel values]       ; r12 is callee-saved: survives the calls

.next_value:
    lea rax, [rel values_end]
    cmp r12, rax
    jae .done

    mov edi, STDOUT
    mov rsi, [r12]
    call print_i64
    test rax, rax
    jnz .write_failed

    add r12, 8
    jmp .next_value

.done:
    mov eax, SYS_EXIT
    mov edi, EXIT_OK
    syscall

.write_failed:
    mov edi, STDERR
    lea rsi, [rel error_text]
    mov edx, error_len
    call write_all              ; result ignored: nowhere else to report

    mov eax, SYS_EXIT
    mov edi, EXIT_OUTPUT_ERROR
    syscall
```

The `Makefile` links three objects. Each object depends on `linux.inc` as
well as its source, so changing a constant reassembles everything:

```make
AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

OBJECTS := numbers.o format.o io.o

numbers: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

test: numbers
	bash test.sh

clean:
	rm -f numbers *.o expected.txt

.PHONY: test clean
```

The program's behavior has not changed, so Chapter 6's `test.sh` applies
unchanged, and `make test` passes all five checks. Keeping the behavior
tests while restructuring the code is what makes the restructuring safe.

## 7.7 Check the stack with GDB

The alignment argument in Section 7.5 can be checked. Stop at each
function's first instruction and print `rsp` modulo 16:

```sh
gdb -q -batch -ex 'break format_i64' -ex run -ex 'print (long)$rsp % 16' \
    -ex 'break write_all' -ex continue -ex 'print (long)$rsp % 16' ./numbers
```

```text
$1 = 8
$2 = 8
```

Both functions start with `rsp` eight past a multiple of 16, as the ABI
requires. The cast is needed because GDB treats `$rsp` as a pointer.

Change `print_i64` to reserve 40 bytes instead of 32 and the same command
prints 0 for `format_i64`: the call now happens on a misaligned stack. The
program still passes every test, because neither function depends on
alignment. That is exactly why misalignment survives testing until the code
calls a function that does depend on it. Check it explicitly when you
review a function that calls others.

## 7.8 Breaking the contract

Two mistakes show how contract violations look from the outside.

Suppose `print_i64` keeps the descriptor in `r12` instead of `rbx`, and
replaces `push rbx` and `pop rbx` with `sub rsp, 8` and `add rsp, 8` to
keep the stack aligned. The function works. The program prints `0` and then
crashes with a segmentation fault. `r12` is callee-saved, and the caller
relied on it: after the first call it held 1, the descriptor, instead of the
table address, and the next `mov rsi, [r12]` read from address 1. The
crash is in the caller, but the bug is in the function.

Suppose instead that `print_i64` forgets `add rsp, 32`. The function pops
the first eight bytes of its buffer into `rbx`, and `ret` jumps to whatever
the next eight bytes happen to contain. The program prints `0` and crashes the same way. A crash right after
a function returns is a reason to count the stack adjustments in that
function.

Both bugs pass a review that reads only the function's own logic. They are
found by checking the function against the convention: every callee-saved
register that is written is saved and restored, and every adjustment to
`rsp` is undone on every path to `ret`.

## 7.9 Ask the agent for the contract

When an agent writes a function, ask for the contract before the code, and
then hold the code to it:

> Write `print_hex_u64` in NASM for x86-64 Linux, following the System V
> AMD64 ABI. Start with a comment that gives its inputs, outputs, the
> registers it changes, and its stack use. It must call `write_all` from
> `io.asm` and must not change any callee-saved register without saving and
> restoring it. For every `call`, show the value of `rsp` modulo 16 at that
> point, counting from function entry. Add the function to `make test` with
> a check of its output.

Review the result against these questions:

- Is every callee-saved register the function writes pushed on entry and
  popped on every exit path, in reverse order?
- Does every value needed after a `call` live in a callee-saved register or
  in memory the function owns?
- Is `rsp` a multiple of 16 at each `call`, and back to its entry value at
  each `ret`?
- Does the contract comment match the code: the registers it claims to
  change, and the buffer sizes it claims to need?

The functions so far work on single values. The next chapter works on
sequences of them, arrays and strings, using the addressing modes that make
indexed access possible, and reads the program's command-line arguments,
which arrive as an array of strings on the stack.
