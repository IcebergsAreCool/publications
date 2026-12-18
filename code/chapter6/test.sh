#!/bin/bash
# Behavior tests for numbers. Run from the directory that contains ./numbers.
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

printf '%d\n' 0 7 -7 10 1000000007 -1 \
    9223372036854775807 -9223372036854775808 > expected.txt

timeout 10 ./numbers > out.txt 2> err.txt
status=$?
check "exits with 0" test "$status" -eq 0
check "writes each value in decimal" cmp -s expected.txt out.txt
check "writes nothing to standard error" test ! -s err.txt

timeout 10 ./numbers > /dev/full 2> err.txt
status=$?
check "full device exits with 1" test "$status" -eq 1
check "full device is reported" \
    grep -qx 'numbers: cannot write to standard output' err.txt

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
