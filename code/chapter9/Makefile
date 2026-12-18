AS      := nasm
ASFLAGS := -f elf64 -Werror
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2
LDFLAGS := -Wl,--fatal-warnings

LIBRARY := strings.o format.o io.o

all: args demo

args: args.o
	$(CC) $(LDFLAGS) -o $@ $^

demo: demo.o $(LIBRARY)
	$(CC) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

demo.o: demo.c asmlib.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: all
	bash test.sh

clean:
	rm -f args demo *.o

.PHONY: all test clean
