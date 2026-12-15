CFLAGS ?= -O2 -Wall -Wextra

.PHONY: all clean
all: mod_alloc

mod_alloc: mod_alloc.c
	gcc $(CFLAGS) $(LDFLAGS) -o $@ $< $(LDLIBS)

clean:
	rm mod_alloc
