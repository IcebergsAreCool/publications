AS      := nasm
ASFLAGS := -f elf64 -Werror
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2
LDFLAGS := -Wl,--fatal-warnings

OBJECTS := test_count.o reference.o count.o abi_check.o

test_count: $(OBJECTS)
	$(CC) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: test_count count.o
	bash inspect.sh count.o
	timeout 60 ./test_count

clean:
	rm -f test_count *.o

.PHONY: test clean
