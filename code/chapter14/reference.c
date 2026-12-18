/* Reference model of count_buffer: written for clarity, not speed. */
#include "counts.h"

static int is_space(unsigned char byte)
{
    /* Space, tab, newline, vertical tab, form feed, carriage return. */
    return byte == ' ' || (byte >= '\t' && byte <= '\r');
}

void count_buffer_reference(struct counts *counts,
                            const unsigned char *buffer, size_t length)
{
    for (size_t i = 0; i < length; i++) {
        unsigned char byte = buffer[i];

        if (byte == '\n')
            counts->lines++;
        if (is_space(byte)) {
            counts->in_word = 0;
        } else if (!counts->in_word) {
            counts->in_word = 1;
            counts->words++;
        }
    }
    counts->bytes += length;
}
