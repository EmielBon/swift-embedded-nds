#include <stddef.h>
#include <stdint.h>

void semi_writec(const char *c);

int putchar(int c) { char ch = (char)c; semi_writec(&ch); return c; }
void put_string(const char *s) { while (*s) putchar(*s++); }
void put_bytes(const unsigned char *s, int n) { while (n-- > 0) putchar(*s++); }

static void put_hex(uint32_t v) {
    for (int i = 28; i >= 0; i -= 4) putchar("0123456789abcdef"[(v >> i) & 15]);
}
void put_hex_line(const char *label, uint32_t v) { put_string(label); put_hex(v); putchar('\n'); }

void trap_report(uint32_t lr, int kind) {
    put_string(kind == 1 ? "\nTRAP (undefined instruction), lr=" : "\nABORT, lr=");
    put_hex(lr);
    putchar('\n');
}

// Bump allocator, so the test doesn't depend on the libc heap.
extern char __heap_start[], __heap_end[];
static char *heap_next = __heap_start;
int posix_memalign(void **out, size_t alignment, size_t size) {
    uintptr_t p = ((uintptr_t)heap_next + alignment - 1) & ~(alignment - 1);
    if (p + size > (uintptr_t)__heap_end) { put_string("OUT OF MEMORY\n"); return 12; }
    heap_next = (char *)(p + size);
    *out = (void *)p;
    return 0;
}
void free(void *p) { (void)p; }

// Single-threaded stand-ins for functions that libnds and the DS runtime give.
#include <stdbool.h>
uint32_t __atomic_load_4(const volatile void *p, int o) { (void)o; return *(const volatile uint32_t *)p; }
void __atomic_store_4(volatile void *p, uint32_t v, int o) { (void)o; *(volatile uint32_t *)p = v; }
uint32_t __atomic_fetch_add_4(volatile void *p, uint32_t v, int o) { (void)o; uint32_t old = *(volatile uint32_t *)p; *(volatile uint32_t *)p = old + v; return old; }
uint32_t __atomic_fetch_sub_4(volatile void *p, uint32_t v, int o) { (void)o; uint32_t old = *(volatile uint32_t *)p; *(volatile uint32_t *)p = old - v; return old; }
bool __atomic_compare_exchange_4(volatile void *p, void *expected, uint32_t desired, bool weak, int s, int f) {
    (void)weak; (void)s; (void)f;
    uint32_t cur = *(volatile uint32_t *)p;
    if (cur == *(uint32_t *)expected) { *(volatile uint32_t *)p = desired; return true; }
    *(uint32_t *)expected = cur; return false;
}
int getentropy(void *buf, size_t n) { for (size_t i = 0; i < n; i++) ((char *)buf)[i] = (char)(i * 7 + 1); return 0; }
int read(int fd, void *b, size_t n) { (void)fd; (void)b; (void)n; return -1; }
int write(int fd, const void *b, size_t n) { (void)fd; for (size_t i = 0; i < n; i++) putchar(((const char *)b)[i]); return (int)n; }
long lseek(int fd, long o, int w) { (void)fd; (void)o; (void)w; return -1; }
int close(int fd) { (void)fd; return -1; }
void semi_exit(void);
void _exit(int c) { (void)c; put_string("_exit called\n"); semi_exit(); for (;;) {} }
