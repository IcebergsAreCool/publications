#!/bin/bash
# Check security-relevant properties of a linked executable.
set -u

program=$1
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

segments=$(readelf -lW "$program")
dynamic=$(readelf -dW "$program")

stack_flags() {
    awk '$1 == "GNU_STACK" { print $7 }' <<< "$segments"
}
no_writable_code() {
    ! grep -qE '^\s+LOAD\s.*\sRWE\s' <<< "$segments"
}
no_text_relocations() {
    ! grep -qE '\((TEXTREL|FLAGS)\).*TEXTREL' <<< "$dynamic"
}

check "stack is marked non-executable" test "$(stack_flags)" = RW
check "no segment is both writable and executable" no_writable_code
check "no text relocations" no_text_relocations

if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
