#!/bin/bash
# Static checks of an object file that implements count_buffer.
set -u

object=${1:-count.o}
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

listing=$(objdump -d --no-show-raw-insn -Mintel "$object" | grep -P '^\s+[0-9a-f]+:')
absent() {    # absent PATTERN: no instruction in the listing matches
    ! grep -qP "$1" <<< "$listing"
}

check "exports only count_buffer" \
    test "$(nm -g --defined-only "$object" | awk '{ print $3 }')" = count_buffer
check "has no undefined symbols" test -z "$(nm -u "$object")"
check "calls nothing" absent '\bcall\b'
check "uses no stack" absent '\b(push|pop|rsp|esp)\b'
check "leaves callee-saved registers alone" \
    absent '\b([re]?bx|bl|bh|[re]?bp|bpl|r1[2-5][dwb]?)\b'
printf '..    %s instructions\n' "$(wc -l <<< "$listing")"

if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
