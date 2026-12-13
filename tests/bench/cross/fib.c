#include <stdio.h>
#include <stdint.h>

static int64_t fib(int64_t n) {
    if (n == 0) {
        return 0;
    }
    if (n == 1) {
        return 1;
    }
    return fib(n - 1) + fib(n - 2);
}

int main(int argc, char **argv) {
    (void)argv;
    int64_t n = 34;
    if (argc > 1000) {
        n -= 1;
    }
    printf("%lld\n", (long long)fib(n));
    return 0;
}
