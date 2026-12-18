AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

check: check.o values.o
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: check
	./check

clean:
	rm -f check *.o

.PHONY: test clean
