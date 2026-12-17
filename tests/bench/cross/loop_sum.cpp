#include <cstdint>
#include <cstdio>

int main(int argc, char** argv) {
    (void)argv;
    int64_t limit = 50000000;
    if (argc > 1000) {
        limit -= static_cast<int64_t>(argc);
    }
    int64_t s = 0;
    int64_t i = 0;
    while (i < limit) {
        s += i & 1023;
        i += 1;
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
