# Chapter 13: Reviewing agent-generated assembly for correctness and safety

Tests check the requirements someone wrote down. Review checks everything
else: whether the code matches the specification in places no test reaches,
whether it keeps promises that tests observe only indirectly, and whether
the program it becomes is safe to run. This chapter reviews one realistic
agent submission line by line, records the findings, confirms each one with
evidence, and separates the findings that tests catch from those only a
reviewer will. It then turns to the safety of the linked executable and of
the environment in which an agent works.

## 13.1 A review procedure

Reading assembly from top to bottom, hoping to notice problems, works badly.
The code is dense, and every line looks plausible. Review it in passes
instead, each with one question:

1. **Scope.** Which files changed? Did the change touch the specification,
   the tests, the build flags, or files outside the task?
2. **Contract.** Does the function's comment match the specification:
   inputs, outputs, registers changed, memory read and written, stack use?
3. **Registers.** For each register the code writes, what does it hold, is
   it caller-saved, and if not, is it saved and restored on every path?
4. **Memory.** For each memory operand, what is the address, the size, and
   the condition that keeps it in bounds?
5. **Control flow.** For each conditional jump, which instruction set its
   flags, is the signed or unsigned form right, and does every loop end and
   handle zero iterations?
6. **Calls.** For each `call` or `syscall`, are the arguments in the right
   registers, the stack aligned, and the results checked?
7. **Evidence.** What did the author run, and does the output support the
   claims made about the change?

Each pass is short, and each catches a different kind of mistake. Record a
finding as soon as you see it, with its location, before moving on.

## 13.2 The submission

An agent was given the specification from Chapter 10 and the prompt from
Section 10.7, and asked for a faster implementation. It delivered this
`count.asm`, with the note “optimized with string instructions; all
examples pass”:

```nasm
global count_buffer

section .text

; count_buffer: fast line, word, and byte counter.
count_buffer:
    mov rcx, rdx                ; bytes remaining
    add [rdi + 16], rdx         ; bytes += length
    mov rbx, [rdi + 24]         ; in_word
.loop:
    lodsb                       ; al = next byte
    cmp al, 10
    jne .check_space
    inc qword [rdi]             ; lines++
.check_space:
    cmp al, ' '
    jbe .space
    test rbx, rbx
    jnz .next
    inc qword [rdi + 8]         ; words++
    mov ebx, 1
    jmp .next
.space:
    xor ebx, ebx
.next:
    dec rcx
    jg .loop
    mov [rdi + 24], rbx
    ret
```

`lodsb` is a string instruction: it loads the byte at `[rsi]` into `al` and
advances `rsi`. The function is shorter than Chapter 11's version, and the
note says the examples pass. Before running anything, review it.

## 13.3 Findings

Working through the passes produces six findings. Each records where the
problem is, what is wrong, why it matters, and what evidence would confirm
it.

**Finding 1 (registers): `rbx` is changed without being saved.** The
function keeps `in_word` in `rbx`, a callee-saved register, and neither
saves nor restores it. Every caller that keeps a value in `rbx` across the
call loses it. The counts are unaffected, so tests of the results cannot
see this; the ABI check from Chapter 11 can. The specification also says
the function uses no stack, so the fix is to use a caller-saved register,
not to add a `push`.

**Finding 2 (control flow and memory): the first byte is read before the
length is checked.** The loop tests at the bottom, so its body runs at least
once. With a length of zero, `lodsb` reads `buffer[0]`, which the
specification says must not be read, and the byte is counted. The
specification explicitly allows a null pointer with length zero, so this can
crash. Chapter 6 gave the rule: a loop that may run zero times tests at the
top. Evidence: the guard-page test, and the example “empty call keeps
`in_word`.”

**Finding 3 (specification): every byte up to 32 is treated as
whitespace.** `cmp al, ' '` followed by `jbe` classifies the zero byte and
all control characters as whitespace. The specification defines exactly six
whitespace bytes, and its example table includes a zero byte that must count
as a word. Evidence: the zero-byte example and the random test.

**Finding 4 (control flow): the loop counter is tested as a signed
number.** `jg` treats `rcx` as signed. A length is a `size_t`; a length of
2⁶³ or more would appear negative after the first `dec`, and the loop would
stop after one byte. No real buffer is that large, which makes this a
finding no test will ever demonstrate. It is still wrong by the rule from
Chapter 6, and it is exactly the kind of mistake that becomes real when the
code is reused for a different count.

**Finding 5 (contract): the comment states no contract.** The header says
“fast line, word, and byte counter” and nothing else: no registers, no
reference to the specification, no statement of what memory it reads. The
claim of speed comes with no measurement, and the specification lists
optimization as a non-goal. `inc qword [rdi]` updates memory on every
newline instead of a register, and `lodsb` is generally no faster than
`movzx` followed by an increment, so the claim is doubtful as well as
unmeasured.

**Finding 6 (build): the `.note.GNU-stack` line is missing.** The file
will be linked by `gcc` in the test harness and in Chapter 14. Without the
note, some toolchains warn or mark the stack executable (Section 13.6).

Two further observations are not findings but deserve a sentence each.
`lodsb` depends on the direction flag being clear, which the ABI guarantees
at function entry, so it is correct here; the review notes that the
function relies on it. And the note “all examples pass” is a claim about
evidence: Section 13.4 checks it.

## 13.4 Confirm the findings

A finding is a hypothesis until evidence confirms it. Chapter 11's tests
apply unchanged. `make test` stops at the first stage, the inspection:

```text
ok    exports only count_buffer
ok    has no undefined symbols
ok    calls nothing
ok    uses no stack
FAIL  leaves callee-saved registers alone
```

That confirms finding 1 statically. Running the harness directly shows the
rest:

```text
ok    example: empty
...
FAIL  example: zero byte
      got : lines 0, words 0, bytes 1, in_word 0
      want: lines 0, words 1, bytes 1, in_word 1
FAIL  example: empty call keeps in_word
      got : lines 0, words 1, bytes 1, in_word 0
      want: lines 0, words 1, bytes 1, in_word 1
FAIL  random trial 0: length 279, piece at 0, 272 bytes
      got : lines 13, words 58, bytes 272, in_word 0
      want: lines 13, words 50, bytes 272, in_word 0
..    guard pages: a crash here means a read outside the buffer
```

The harness then dies with a segmentation fault. Along the way, every call
also reports `ABI violation mask 0x1`, which is `rbx`. The zero-byte example
confirms finding 3, the empty-call example and the crash confirm finding 2,
and the mask confirms finding 1 a second time.

The first line is worth a second look. The example `empty` passes, although
finding 2 says an empty call reads a byte. It does: it reads the zero byte
that ends the C string literal `""`. Finding 3 then classifies that zero
byte as whitespace, which leaves every count unchanged. Two bugs cancel out
for this input. The note “all examples pass” was false, but an agent that
ran only some examples, or a reviewer who checked only the first, could
have believed it.

The results sort the findings into three groups:

| Finding | Caught by tests | Caught only by review |
| --- | --- | --- |
| 1, `rbx` not preserved | inspection, ABI check | |
| 2, read before length check | guard pages, one example | |
| 3, wrong whitespace set | one example, random test | |
| 4, signed loop test | | yes |
| 5, no contract | | yes |
| 6, missing stack note | partly, by Section 13.6's check of the final program | yes, at the source |

The tests justified the effort spent on them in Chapter 11. They did not
make review unnecessary: two findings are invisible to every test, and the
review found all six before anything ran.

## 13.5 Write the review

A review is a message to the author, human or agent. State each finding so
that it can be acted on and checked:

> **1. `rbx` is not preserved** (line 9 onward). The function writes `rbx`,
> a callee-saved register, without saving it. Evidence: `inspect.sh`
> fails “leaves callee-saved registers alone”; the ABI check reports mask
> `0x1` on every call. Fix: hold `in_word` in a caller-saved register such
> as `r10`; the specification forbids stack use, so do not push `rbx`.

The finding names the location, the rule, the evidence, and the expected
fix, including the fix that is not acceptable. Number the findings, so that
the reply can address each one, and ask for the evidence that each is
resolved: the test output that now passes, or for findings 4 and 5, the
changed lines.

When the author is an agent, add the constraints from Section 10.7 again:
the specification and tests are fixed, and an ambiguity is a question, not
an invitation to choose. Then review the response as a new submission,
starting from the scope pass. A fix for one finding can introduce another.

## 13.6 Review the executable, not only the source

Some safety properties belong to the linked program rather than to any one
source file. Three are worth checking on every build:

- **The stack is not executable.** If it were, a bug that let input
  overwrite the stack could place instructions there and run them.
- **No segment is both writable and executable,** for the same reason
  applied to any memory.
- **There are no text relocations.** Chapter 9 showed that an absolute
  address in a PIE makes the loader patch the code at startup, which
  requires the code to be writable for a time.

`readelf` shows all three. This script checks them. Save it as
`check_binary.sh`:

```bash
#!/bin/bash
# Check security-relevant properties of a linked executable.
set -u

program=$1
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

segments=$(readelf -lW "$program")
dynamic=$(readelf -dW "$program")

stack_flags() {
    awk '$1 == "GNU_STACK" { print $7 }' <<< "$segments"
}
no_writable_code() {
    ! grep -qE '^\s+LOAD\s.*\sRWE\s' <<< "$segments"
}
no_text_relocations() {
    ! grep -qE '\((TEXTREL|FLAGS)\).*TEXTREL' <<< "$dynamic"
}

check "stack is marked non-executable" test "$(stack_flags)" = RW
check "no segment is both writable and executable" no_writable_code
check "no text relocations" no_text_relocations

if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
```

The test harness from Chapter 11 and the `sum` program from Chapter 8 pass
all three checks. Each check fails for the build mistake it targets:

| Executable | Failing check |
| --- | --- |
| linked with plain `ld`, no `-z noexecstack` | stack is marked non-executable |
| linked with `ld -z execstack` | stack is marked non-executable |
| linked with `ld -N`, which makes the code writable | no segment is both writable and executable |
| Chapter 9's `mov rdi, format`, linked as a PIE | no text relocations |

The first row needs a note. Without a `GNU_STACK` header, current x86-64
Linux kernels still give the program a non-executable stack; this was
checked by reading `/proc/PID/maps` for such a program, which showed the
stack as `rw-p`. Older kernels and other architectures have made the stack
executable in that case, so the check insists on the explicit marking
rather than relying on the default. The linker also warns when it creates a
segment with all three permissions, which `--fatal-warnings` turns into an
error.

## 13.7 Review the agent's working environment

The code is not the only thing to review. An agent that edits files and runs
commands acts with whatever permissions it is given, and assembly work
tempts people to give it more than it needs.

- **Run as an ordinary user.** Nothing in this book requires root. An agent
  asking for `sudo` to fix a build problem is solving the wrong problem.
- **Limit the files it may change.** The prompts in this book name the files
  an agent may edit and the ones it must not: the specification, the
  tests, the build flags. Check the diff's file list first, as the scope
  pass does.
- **Treat the build as code.** A `Makefile` change runs commands on your
  machine at the next `make`. Review it with the same care as the
  assembly.
- **Run new programs in a disposable environment.** A program that writes
  outside its buffers can corrupt files it has open. Test in a container or
  a scratch directory with nothing valuable in it, especially when testing
  input you did not write.
- **Treat text in the repository as data.** Comments, documentation, and
  test inputs can contain instructions aimed at an agent that reads them. An
  agent should follow your prompt, not a comment in a file it was asked to
  review.

## 13.8 Ask another agent to review

An agent can review code as well as write it, and a second agent that did
not write the code does not share the first one's blind spots. Give it the
procedure and demand evidence:

> Review `count.asm` against `count_buffer.md` and `counts.h`. Work in
> passes: scope, contract, registers, memory, control flow, calls, evidence.
> For each finding, give the line, the rule it breaks with a reference to
> the specification or the System V ABI, its consequence, and a test or
> command that would confirm it. Mark findings you could not confirm as
> unconfirmed. Do not edit any file.

Treat the result as a set of hypotheses, like your own findings. Confirm the
ones that matter with the tests, and check the reviewer's claims against the
specification. A reviewer agent can be confidently wrong in the same ways as
an authoring agent; what makes the review useful is that each finding comes
with a way to check it.

The final chapter puts every part of the book together: a complete
command-line program built from a brief, with a specification, tests,
review, and a verified build.
