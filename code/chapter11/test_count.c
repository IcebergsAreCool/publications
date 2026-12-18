/* Tests for count_buffer: examples, reference model, ABI, and bounds. */
#define _DEFAULT_SOURCE
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "counts.h"

/* abi_check.asm: calls count_buffer, returns a mask of ABI violations. */
unsigned count_buffer_checked(struct counts *counts,
                              const unsigned char *buffer, size_t length);

static int failures;

static void fail(const char *what)
{
    printf("FAIL  %s\n", what);
    failures++;
}

/* Call the function under test through the ABI check. */
static void count(struct counts *counts, const void *buffer, size_t length)
{
    unsigned violations = count_buffer_checked(counts, buffer, length);

    if (violations != 0) {
        printf("FAIL  ABI violation mask 0x%x (length %zu)\n",
               violations, length);
        failures++;
    }
}

static int same(const struct counts *a, const struct counts *b)
{
    return a->lines == b->lines && a->words == b->words &&
           a->bytes == b->bytes && a->in_word == b->in_word;
}

static void print_counts(const char *label, const struct counts *c)
{
    printf("      %s: lines %" PRIu64 ", words %" PRIu64 ", bytes %" PRIu64
           ", in_word %" PRIu64 "\n",
           label, c->lines, c->words, c->bytes, c->in_word);
}

/* 1. The examples from the specification. */
struct example {
    const char *name;
    const char *first;
    size_t first_length;
    const char *second;          /* NULL: only one call */
    size_t second_length;
    struct counts want;
};

static const struct example examples[] = {
    { "empty", "", 0, NULL, 0, { 0, 0, 0, 0 } },
    { "hello world", "hello world\n", 12, NULL, 0, { 1, 2, 12, 0 } },
    { "spaces around a", "  a  ", 5, NULL, 0, { 0, 1, 5, 0 } },
    { "word split across calls", "a", 1, "b", 1, { 0, 1, 2, 1 } },
    { "word after a boundary", "a", 1, " b", 2, { 0, 2, 3, 1 } },
    { "carriage return", "a\r\nb", 4, NULL, 0, { 1, 2, 4, 1 } },
    { "vertical tab, form feed", "\v\f", 2, NULL, 0, { 0, 0, 2, 0 } },
    { "zero byte", "\0", 1, NULL, 0, { 0, 1, 1, 1 } },
    { "high bytes", "\xff\xfe", 2, NULL, 0, { 0, 1, 2, 1 } },
    { "two newlines", "\n\n", 2, NULL, 0, { 2, 0, 2, 0 } },
    { "empty call keeps in_word", "x", 1, "", 0, { 0, 1, 1, 1 } },
};

static void run_examples(void)
{
    for (size_t i = 0; i < sizeof examples / sizeof examples[0]; i++) {
        const struct example *e = &examples[i];
        struct counts got = { 0 };

        count(&got, e->first, e->first_length);
        if (e->second != NULL)
            count(&got, e->second, e->second_length);
        if (same(&got, &e->want)) {
            printf("ok    example: %s\n", e->name);
        } else {
            printf("FAIL  example: %s\n", e->name);
            print_counts("got ", &got);
            print_counts("want", &e->want);
            failures++;
        }
    }
}

/* 2. Random inputs, split at random points, against the reference model. */
static uint64_t random_state = 0x9e3779b97f4a7c15u;

static uint64_t next_random(void)
{
    /* xorshift64: a fixed seed makes every run test the same inputs. */
    random_state ^= random_state << 13;
    random_state ^= random_state >> 7;
    random_state ^= random_state << 17;
    return random_state;
}

static unsigned char random_byte(void)
{
    switch (next_random() % 4) {
    case 0:
        return (unsigned char)" \t\n\v\f\r"[next_random() % 6];
    case 1:
        return (unsigned char)('a' + next_random() % 26);
    default:
        return (unsigned char)next_random();      /* any byte value */
    }
}

static void run_random(void)
{
    static unsigned char buffer[4096];
    const int trials = 2000;

    for (int trial = 0; trial < trials; trial++) {
        size_t length = next_random() % (sizeof buffer + 1);
        struct counts got = { 0 }, want = { 0 };

        for (size_t i = 0; i < length; i++)
            buffer[i] = random_byte();
        for (size_t at = 0; at < length;) {
            size_t piece = next_random() % (length - at + 1);

            count(&got, buffer + at, piece);
            count_buffer_reference(&want, buffer + at, piece);
            if (!same(&got, &want)) {
                printf("FAIL  random trial %d: length %zu, piece at %zu, "
                       "%zu bytes\n", trial, length, at, piece);
                print_counts("got ", &got);
                print_counts("want", &want);
                failures++;
                return;
            }
            at += piece;
        }
    }
    printf("ok    random: %d inputs match the reference model\n", trials);
}

/* 3. Buffers next to inaccessible pages: reading outside them crashes. */
static void run_guard_pages(void)
{
    size_t page = (size_t)sysconf(_SC_PAGESIZE);
    unsigned char *area = mmap(NULL, 3 * page, PROT_READ | PROT_WRITE,
                               MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);

    if (area == MAP_FAILED || mprotect(area, page, PROT_NONE) != 0 ||
        mprotect(area + 2 * page, page, PROT_NONE) != 0) {
        fail("guard pages: cannot set up memory");
        return;
    }
    unsigned char *start = area + page;           /* after a guard page */
    unsigned char *end = area + 2 * page;         /* before a guard page */
    memset(start, 'x', page);

    printf("..    guard pages: a crash here means a read outside the buffer\n");
    fflush(stdout);
    for (size_t length = 0; length <= page; length++) {
        struct counts at_end = { 0 }, at_start = { 0 };

        count(&at_end, end - length, length);
        count(&at_start, start, length);
        if (at_end.bytes != length || at_start.bytes != length ||
            at_end.words != (length > 0)) {
            fail("guard pages: wrong counts");
            return;
        }
    }
    struct counts empty = { 0 };
    count(&empty, NULL, 0);
    count(&empty, end, 0);
    printf("ok    guard pages: no read outside the buffer\n");
    munmap(area, 3 * page);
}

int main(void)
{
    run_examples();
    run_random();
    run_guard_pages();
    if (failures != 0) {
        printf("%d check(s) failed\n", failures);
        return 1;
    }
    return 0;
}
