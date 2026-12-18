#!/bin/bash
# Output tests for args and demo. Run from the directory that contains them.
set -u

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

timeout 10 ./args one 'two words' > out.txt
check "args exits with 0" test $? -eq 0
check "args lists each argument" \
    cmp -s out.txt <(printf '0 6 ./args\n1 3 one\n2 9 two words\n')

timeout 10 ./demo > out.txt
check "demo exits with 0" test $? -eq 0
check "demo output matches" cmp -s out.txt - <<'END'
parse_i64("42") = 0, value 42
parse_i64("-9223372036854775808") = 0, value -9223372036854775808
parse_i64("12a") = 1, value 0
parse_i64("") = 1, value 0
format_i64 -> "-1234567", 8 characters
END

rm -f out.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
