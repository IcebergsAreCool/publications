/* Functions implemented in assembly (strings.asm, format.asm, io.asm). */
#ifndef ASMLIB_H
#define ASMLIB_H

#include <stddef.h>
#include <stdint.h>

size_t string_length(const char *s);
int parse_i64(const char *s, int64_t *result);
char *format_i64(int64_t value, char *end);
long write_all(int fd, const void *buffer, size_t length);

#endif
