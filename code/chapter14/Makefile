AS      := nasm
ASFLAGS := -f elf64 -Werror
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2

OBJECTS := wcount.o count.o format.o strings.o io.o

all: wcount refcount test_count

wcount: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

refcount: refcount.o reference.o
	$(CC) -o $@ $^

test_count: test_count.o reference.o count.o abi_check.o
	$(CC) -Wl,--fatal-warnings -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

%.o: %.c counts.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: all
	bash inspect.sh count.o
	timeout 60 ./test_count
	bash test.sh
	bash check_binary.sh wcount

clean:
	rm -rf wcount refcount test_count *.o data

.PHONY: all test clean
