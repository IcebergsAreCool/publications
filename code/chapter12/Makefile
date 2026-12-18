AS      := nasm
ASFLAGS := -f elf64 -Werror -g -F dwarf
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -g -O0
LDFLAGS := -Wl,--fatal-warnings

# The implementation to test: make COUNT=count_bug_state.asm
COUNT   ?= count.asm

test_count: test_count.o reference.o count.o abi_check.o
	$(CC) $(LDFLAGS) -o $@ $^

count.o: $(COUNT) .count-source
	$(AS) $(ASFLAGS) -o $@ $<

# Rebuild count.o whenever COUNT names a different file.
.count-source: FORCE
	@echo '$(COUNT)' | cmp -s - $@ || echo '$(COUNT)' > $@

abi_check.o: abi_check.asm
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: test_count
	timeout 60 ./test_count

debug-state: test_count
	gdb -q -batch -x session1.gdb ./test_count
	gdb -q -batch -x session2.gdb ./test_count

debug-bounds: test_count
	gdb -q -batch -x session3.gdb ./test_count

clean:
	rm -f test_count *.o .count-source

.PHONY: test debug-state debug-bounds clean FORCE
