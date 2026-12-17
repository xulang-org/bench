#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr size_t n = 4096;
    std::vector<int64_t> a(n);
    for (size_t i = 0; i < n; ++i) {
        a[i] = static_cast<int64_t>(i & 1023);
    }
    for (int64_t t = 0; t < 20000; ++t) {
        for (size_t i = 1; i < n; ++i) {
            a[i] = a[i] + (a[i - 1] & 1023);
        }
    }
    std::printf("%lld\n", static_cast<long long>(a[n - 1]));
    return 0;
}
