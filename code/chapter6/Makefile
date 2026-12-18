AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

numbers: numbers.o
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: numbers
	bash test.sh

clean:
	rm -f numbers *.o expected.txt

.PHONY: test clean
