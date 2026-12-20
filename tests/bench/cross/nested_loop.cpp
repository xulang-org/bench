#include <cstdint>
#include <cstdio>

int main() {
    int64_t s = 0;
    for (int64_t i = 0; i < 8000; ++i) {
        for (int64_t j = 0; j < 8000; ++j) {
            s += (i * j) & 1023;
        }
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
