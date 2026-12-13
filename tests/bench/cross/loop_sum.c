#include <stdio.h>
#include <stdint.h>

int main(int argc, char **argv) {
    (void)argv;
    int64_t limit = 50000000;
    if (argc > 1000) {
        limit -= (int64_t)argc;
    }
    int64_t s = 0;
    int64_t i = 0;
    while (i < limit) {
        s += i & 1023;
        i += 1;
    }
    printf("%lld\n", (long long)s);
    return 0;
}
