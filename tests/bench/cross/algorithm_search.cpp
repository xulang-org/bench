#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t n = 131072;
    std::vector<int64_t> a(static_cast<size_t>(n));
    for (int64_t i = 0; i < n; ++i) {
        a[static_cast<size_t>(i)] = i * 3;
    }
    int64_t total = 0;
    for (int64_t q = 0; q < 4000000; ++q) {
        const int64_t v = ((q * 1103515245 + 12345) & 0x3FFFF) * 3;
        auto it = std::lower_bound(a.begin(), a.end(), v);
        total += static_cast<int64_t>(it - a.begin());
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
