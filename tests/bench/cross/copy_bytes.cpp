#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr size_t n = 1048576;
    std::vector<int64_t> src(n);
    std::vector<int64_t> dst(n);
    for (size_t i = 0; i < n; ++i) {
        const int64_t v = static_cast<int64_t>(i & 1023);
        src[i] = v;
        dst[i] = v;
    }
    for (int64_t t = 0; t < 80; ++t) {
        for (size_t i = 0; i < n; ++i) {
            dst[i] = src[i];
        }
    }
    int64_t s = 0;
    for (size_t i = 0; i < n; ++i) {
        s += dst[i];
    }
    std::printf("%lld\n", static_cast<long long>(s));
    return 0;
}
