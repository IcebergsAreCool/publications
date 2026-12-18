AS      := nasm
ASFLAGS := -f elf64 -Werror
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

OBJECTS := sum.o strings.o format.o io.o

sum: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

test: sum
	bash test.sh

clean:
	rm -f sum *.o

.PHONY: test clean
