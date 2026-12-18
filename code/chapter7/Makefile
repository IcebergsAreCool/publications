AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

OBJECTS := numbers.o format.o io.o

numbers: $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

test: numbers
	bash test.sh

clean:
	rm -f numbers *.o expected.txt

.PHONY: test clean
