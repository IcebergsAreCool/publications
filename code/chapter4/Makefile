AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

PROGRAMS := checked lines

all: $(PROGRAMS)

$(PROGRAMS): %: %.o
	$(LD) $(LDFLAGS) -o $@ $<

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: all
	./checked > /dev/null
	./checked >&-; test $$? -eq 9
	test "$$(timeout 5 ./lines)" = "$$(printf 'line\nline\nline')"

clean:
	rm -f $(PROGRAMS) *.o

.PHONY: all test clean
