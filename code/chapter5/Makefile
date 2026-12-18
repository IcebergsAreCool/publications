AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

emit: emit.o
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: emit
	bash test.sh

clean:
	rm -f emit *.o expected.txt

.PHONY: test clean
