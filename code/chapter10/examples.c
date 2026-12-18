#include <stdio.h>
#include <string.h>
#include "counts.h"
static void run(const char *label, const char *a, size_t al, const char *b, size_t bl)
{
    struct counts c = {0};
    count_buffer_reference(&c, (const unsigned char *)a, al);
    if (b) count_buffer_reference(&c, (const unsigned char *)b, bl);
    printf("%-22s %llu %llu %llu %llu\n", label, (unsigned long long)c.lines, (unsigned long long)c.words,
           (unsigned long long)c.bytes, (unsigned long long)c.in_word);
}
int main(void)
{
    run("empty", "", 0, NULL, 0);
    run("hello world\\n", "hello world\n", 12, NULL, 0);
    run("two spaces a", "  a  ", 5, NULL, 0);
    run("a | b", "a", 1, "b", 1);
    run("a | ' b'", "a", 1, " b", 2);
    run("a\\r\\nb", "a\r\nb", 4, NULL, 0);
    run("\\v\\f", "\v\f", 2, NULL, 0);
    run("NUL", "\0", 1, NULL, 0);
    run("\\xff\\xfe", "\xff\xfe", 2, NULL, 0);
    run("\\n\\n", "\n\n", 2, NULL, 0);
    run("x | empty", "x", 1, "", 0);
    return 0;
}
