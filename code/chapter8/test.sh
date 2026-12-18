#!/bin/bash
# Behavior tests for sum. Run from the directory that contains ./sum.
set -u

failures=0

same() {    # same FILE TEXT: FILE holds TEXT and a newline, or is empty
    if [ -z "$2" ]; then
        test ! -s "$1"
    else
        cmp -s "$1" <(printf '%s\n' "$2")
    fi
}

case_() {    # case_ STATUS OUTPUT ERROR ARGUMENT...
    local want_status=$1 want_out=$2 want_err=$3
    shift 3
    timeout 10 ./sum "$@" > out.txt 2> err.txt
    local status=$?
    if [ "$status" -eq "$want_status" ] && same out.txt "$want_out" &&
        same err.txt "$want_err"; then
        printf 'ok    sum %s\n' "$*"
    else
        printf 'FAIL  sum %s (status %s)\n' "$*" "$status"
        failures=$((failures + 1))
    fi
}

max=9223372036854775807
min=-9223372036854775808
bad='sum: not a valid integer: '
range='sum: result out of range'

case_ 0 0             ''
case_ 0 6             ''              1 2 3
case_ 0 -2            ''              -5 3
case_ 0 "$max"        ''              "$max"
case_ 0 "$min"        ''              "$min"
case_ 0 -1            ''              "$max" "$min"
case_ 0 0             ''              -0
case_ 3 ''            "$range"        "$max" 1
case_ 3 ''            "$range"        "$min" -1
case_ 2 ''            "${bad}9223372036854775808"   9223372036854775808
case_ 2 ''            "${bad}-9223372036854775809"  -9223372036854775809
case_ 2 ''            "${bad}99999999999999999999"  99999999999999999999
case_ 2 ''            "${bad}12a"     12a
case_ 2 ''            "${bad}"        ''
case_ 2 ''            "${bad}-"       -
case_ 2 ''            "${bad}+5"      +5
case_ 2 ''            "${bad}1/2"     1/2
case_ 2 ''            "${bad}1:2"     1:2
case_ 2 ''            "${bad}x"       5 x 7

timeout 10 ./sum 1 2 > /dev/full 2> err.txt
status=$?
if [ "$status" -eq 1 ] && same err.txt 'sum: cannot write to standard output'
then
    printf 'ok    sum 1 2 > /dev/full\n'
else
    printf 'FAIL  sum 1 2 > /dev/full (status %s)\n' "$status"
    failures=$((failures + 1))
fi

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
