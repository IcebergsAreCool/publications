#!/bin/bash
# Behavior tests for emit. Run from the directory that contains ./emit.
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

message='emit: cannot write to standard output'
yes 0123456789 | head -n 256 > expected.txt

timeout 10 ./emit > out.txt 2> err.txt
status=$?
check "normal run exits with 0" test "$status" -eq 0
check "normal run writes the full output" cmp -s expected.txt out.txt
check "normal run writes nothing to standard error" test ! -s err.txt

timeout 10 sh -c 'exec ./emit >&-' 2> err.txt
status=$?
check "closed output exits with 1" test "$status" -eq 1
check "closed output is reported" grep -qx "$message" err.txt

timeout 10 ./emit > /dev/full 2> err.txt
status=$?
check "full device exits with 1" test "$status" -eq 1
check "full device is reported" grep -qx "$message" err.txt

(ulimit -f 1; trap '' XFSZ; exec timeout 10 ./emit > out.txt 2> err.txt)
status=$?
check "size limit exits with 1" test "$status" -eq 1
check "size limit keeps the first 1024 bytes" \
    cmp -s out.txt <(head -c 1024 expected.txt)
check "size limit is reported" grep -qx "$message" err.txt

timeout 30 gdb -q -batch -ex 'catch syscall write' -ex 'run > out.txt 2> err.txt' \
    -ex 'set $rdx = 1000' -ex 'delete' -ex 'continue' ./emit > /dev/null 2>&1
check "short write is completed" cmp -s expected.txt out.txt

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
