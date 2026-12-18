#!/bin/bash
# Behavior tests for wcount. Run from the directory that contains ./wcount
# and ./refcount.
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

same() {    # same FILE TEXT: FILE holds TEXT and a newline, or is empty
    if [ -z "$2" ]; then
        test ! -s "$1"
    else
        cmp -s "$1" <(printf '%s\n' "$2")
    fi
}

run() {    # run ARGUMENT...: run wcount, keeping output, errors, status
    timeout 10 ./wcount "$@" > out.txt 2> err.txt
    status=$?
}

# Test data: text larger than the 64 KiB read buffer, binary data, nothing.
mkdir -p data/directory
seq 1 200000 | sed 's/$/ apples and oranges/' > data/text.txt
seq 1 50000 | gzip -n > data/binary.gz
: > data/empty.txt
text=$(./refcount < data/text.txt)

for file in data/text.txt data/binary.gz data/empty.txt; do
    run "$file"
    check "$file exits with 0" test "$status" -eq 0
    check "$file matches the reference model" \
        same out.txt "$(./refcount < "$file") $file"
done

timeout 10 ./wcount < data/text.txt > out.txt 2> err.txt
check "standard input is counted without a name" same out.txt "$text"

run data/text.txt
check "ASCII text matches wc" \
    same out.txt "$(wc data/text.txt | awk '{ print $1, $2, $3, $4 }')"

run data/text.txt data/empty.txt
check "two files are followed by a total" cmp -s out.txt \
    <(printf '%s data/text.txt\n0 0 0 data/empty.txt\n%s total\n' "$text" "$text")

run data/missing.txt data/empty.txt
check "a missing file exits with 1" test "$status" -eq 1
check "a missing file is reported" \
    same err.txt 'wcount: data/missing.txt: cannot open'
check "later files are still counted" \
    cmp -s out.txt <(printf '0 0 0 data/empty.txt\n0 0 0 total\n')

run data/directory
check "an unreadable file exits with 1" test "$status" -eq 1
check "an unreadable file is reported" \
    same err.txt 'wcount: data/directory: cannot read'
check "an unreadable file prints no counts" test ! -s out.txt

timeout 10 ./wcount data/text.txt > /dev/full 2> err.txt
status=$?
check "an output error exits with 2" test "$status" -eq 2
check "an output error is reported" \
    same err.txt 'wcount: cannot write to standard output'

rm -f out.txt err.txt
if [ "$failures" -ne 0 ]; then
    printf '%d check(s) failed\n' "$failures"
    exit 1
fi
