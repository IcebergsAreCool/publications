# Specification: `count_buffer`

## Purpose

Count lines, words, and bytes in a sequence of buffers, accumulating totals
across calls.

## Interface

See `counts.h`. Under the System V AMD64 ABI:

- `rdi`: address of a `struct counts` (fields at offsets 0, 8, 16, 24)
- `rsi`: address of the buffer
- `rdx`: length of the buffer in bytes
- No return value.

A caller starts with a structure of zeros and calls the function once per
buffer.

## Definitions

- A **whitespace byte** is one of: space (32), tab (9), newline (10),
  vertical tab (11), form feed (12), carriage return (13).
- Every other byte, including zero and bytes 128 to 255, is a **word byte**.
- A **word** starts at each word byte that is the first byte of the input or
  follows a whitespace byte. Across calls, "follows" refers to the last byte
  of the previous call, as recorded in `in_word`.
- A **line** is counted for each newline byte.

## Behavior

For each call:

1. `lines` increases by the number of newline bytes in the buffer.
2. `words` increases by the number of words that start in the buffer.
3. `bytes` increases by `length`.
4. `in_word` becomes 1 if the buffer's last byte is a word byte, and 0 if it
   is a whitespace byte. If `length` is zero, it is unchanged.

## Examples

Each row starts from a zeroed structure; `|` separates consecutive calls.

| Input | lines | words | bytes | in_word |
| --- | --- | --- | --- | --- |
| (empty) | 0 | 0 | 0 | 0 |
| `hello world\n` | 1 | 2 | 12 | 0 |
| two spaces, `a`, two spaces | 0 | 1 | 5 | 0 |
| `a` \| `b` | 0 | 1 | 2 | 1 |
| `a` \| space, `b` | 0 | 2 | 3 | 1 |
| `a\r\nb` | 1 | 2 | 4 | 1 |
| `\v\f` | 0 | 0 | 2 | 0 |
| one zero byte | 0 | 1 | 1 | 1 |
| bytes 255 and 254 | 0 | 1 | 2 | 1 |
| `\n\n` | 2 | 0 | 2 | 0 |
| `x` \| (empty) | 0 | 1 | 1 | 1 |

`reference.c` is the reference model; `examples.c` reproduces this table
from it.

## Preconditions

- `counts` points to a writable `struct counts`.
- If `length` is greater than zero, `buffer` points to at least `length`
  readable bytes.
- If `length` is zero, `buffer` is not read and may be any value.
- The function does not check these conditions.

## Resources

- Reads only `buffer[0]` to `buffer[length - 1]` and the structure.
- Writes only the structure.
- Preserves `rbx`, `rbp`, `rsp`, `r12` to `r15`; leaves the direction flag
  clear.
- Calls no other function; uses no stack beyond its return address.

## Non-goals

- No interpretation of multibyte characters.
- No detection of overflow of the 64-bit counts.
- No optimization; a byte-at-a-time loop is acceptable.

## Evidence

`make test` builds the implementation and the C test harness and runs:

- the examples above,
- a comparison with the reference model on random inputs split at random
  points,
- a check that callee-saved registers are preserved,
- a check that no byte outside the buffer is read.
