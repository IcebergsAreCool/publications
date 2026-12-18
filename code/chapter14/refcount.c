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
