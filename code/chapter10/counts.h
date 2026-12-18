/* Line, word, and byte counting: the interface of count_buffer. */
#ifndef COUNTS_H
#define COUNTS_H

#include <stddef.h>
#include <stdint.h>

struct counts {
    uint64_t lines;   /* offset  0: newline bytes seen */
    uint64_t words;   /* offset  8: words started */
    uint64_t bytes;   /* offset 16: bytes seen */
    uint64_t in_word; /* offset 24: 1 if the last byte seen was a word byte */
};

/* The assembly code depends on this layout. */
_Static_assert(offsetof(struct counts, lines) == 0, "lines at 0");
_Static_assert(offsetof(struct counts, words) == 8, "words at 8");
_Static_assert(offsetof(struct counts, bytes) == 16, "bytes at 16");
_Static_assert(offsetof(struct counts, in_word) == 24, "in_word at 24");
_Static_assert(sizeof(struct counts) == 32, "32 bytes in all");

void count_buffer(struct counts *counts, const unsigned char *buffer,
                  size_t length);

void count_buffer_reference(struct counts *counts,
                            const unsigned char *buffer, size_t length);

#endif
