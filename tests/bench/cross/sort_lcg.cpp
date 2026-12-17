#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t n = 100000;
    std::vector<int64_t> a(n);
    uint64_t x = 12345;
    for (int64_t i = 0; i < n; ++i) {
        x = (x * 1103515245ULL + 12345ULL) & 0x7FFFFFFFULL;
        a[static_cast<size_t>(i)] = static_cast<int64_t>(x);
    }
    std::sort(a.begin(), a.end());
    std::printf("%lld\n", static_cast<long long>(a[0] + a[50000] * 2 + a[99999] * 3));
    return 0;
}
