#define UARTDR 0x9000000

#define MULDEV_BASE 0x9008000
#define MULDEV_A   (MULDEV_BASE + 0x00)
#define MULDEV_B   (MULDEV_BASE + 0x04)
#define MULDEV_RES (MULDEV_BASE + 0x08)

typedef unsigned char uint8_t;
typedef long unsigned int uint32_t;

void pl011_putc(const uint8_t c) {
    *(volatile uint8_t *)UARTDR = c;
}

void print_uint32(uint32_t val) {
    char buf[10] = {};
    int i = 0;
    while (val != 0) {
        buf[i++] = '0' + val % 10;
        val /= 10;
    }

    for (i = i - 1; i >= 0; i--)
        pl011_putc(buf[i]);

    pl011_putc('\n');
}

void muldev_set(uint32_t addr, uint32_t val) {
    *(volatile uint32_t *)addr = val;
}

uint32_t muldev_get(uint32_t addr) {
    return *(volatile uint32_t *)addr;
}

void _start() {
    muldev_set(MULDEV_A, 2);
    muldev_set(MULDEV_B, 3);
    print_uint32(muldev_get(MULDEV_RES));

    muldev_set(MULDEV_B, 4);
    print_uint32(muldev_get(MULDEV_RES));

    muldev_set(MULDEV_A, 5);
    print_uint32(muldev_get(MULDEV_RES));
}
