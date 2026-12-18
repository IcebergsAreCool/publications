CC     := gcc
CFLAGS := -std=c17 -Wall -Wextra -O2

examples: examples.c reference.c counts.h
	$(CC) $(CFLAGS) -o $@ examples.c reference.c

clean:
	rm -f examples

.PHONY: clean
