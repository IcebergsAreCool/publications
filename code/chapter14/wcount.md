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
