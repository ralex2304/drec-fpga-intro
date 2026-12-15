/*
 * AI generated
 */

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int try_alloc(int fd, char method, unsigned long size)
{
	char command[32];
	int len = snprintf(command, sizeof(command), "%c %lu\n", method, size);
	ssize_t result = write(fd, command, len);

	if (result == len)
		return 1;
	if (result < 0 && errno == ENOMEM)
		return 0;
	if (result < 0)
		perror("write");
	else
		fputs("Short write to /dev/mod_alloc\n", stderr);
	exit(1);
}

static unsigned long find_max(int fd, char method, unsigned long limit)
{
	unsigned long low = 0, high = 1;

	while (try_alloc(fd, method, high)) {
		if (high == limit)
			return high;
		low = high;
		high = high > limit / 2 ? limit : high * 2;
	}

	while (high - low > 1) {
		unsigned long mid = low + (high - low) / 2;

		if (try_alloc(fd, method, mid))
			low = mid;
		else
			high = mid;
	}
	return low;
}

int main(int argc, char **argv)
{
	int search = argc == 4 && !strcmp(argv[1], "max");
	const char *method, *bytes;
	char *end;
	unsigned long size;
	int fd, ok = 1;

	if (argc != 3 && !search)
		goto usage;
	method = argv[1 + search];
	bytes = argv[2 + search];
	if (strcmp(method, "kmalloc") && strcmp(method, "vmalloc"))
		goto usage;
	errno = 0;
	size = strtoul(bytes, &end, 10);
	if (*bytes < '0' || *bytes > '9' || *end || !size || errno)
		goto usage;

	fd = open("/dev/mod_alloc", O_WRONLY);
	if (fd < 0) {
		perror("/dev/mod_alloc");
		return 1;
	}

	if (search) {
		unsigned long max = find_max(fd, method[0], size);

		printf("%s: %lu bytes%s\n", method, max,
		       max == size ? " (limit reached)" : "");
		ok = max != 0;
	} else {
		ok = try_alloc(fd, method[0], size);
		printf("%s: %lu bytes: %s\n", method, size, ok ? "OK" : "ENOMEM");
	}
	close(fd);
	return !ok;

usage:
	fprintf(stderr, "Usage: %s [max] {kmalloc|vmalloc} BYTES\n", argv[0]);
	return 2;
}
