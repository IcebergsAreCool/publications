#include <inttypes.h>
#include <stdio.h>

#include "asmlib.h"

int main(void)
{
    const char *inputs[] = { "42", "-9223372036854775808", "12a", "" };

    for (size_t i = 0; i < sizeof inputs / sizeof inputs[0]; i++) {
        int64_t value = 0;
        int status = parse_i64(inputs[i], &value);
        printf("parse_i64(\"%s\") = %d, value %" PRId64 "\n",
               inputs[i], status, value);
    }

    char buffer[32];
    char *end = buffer + sizeof buffer - 1;
    *end = '\0';
    char *text = format_i64(-1234567, end);
    printf("format_i64 -> \"%s\", %zu characters\n",
           text, string_length(text));
    return 0;
}
