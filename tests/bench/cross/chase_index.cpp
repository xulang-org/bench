#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr size_t n = 65536;
    std::vector<int64_t> nxt(n);
    for (size_t i = 0; i < n; ++i) {
        nxt[i] = static_cast<int64_t>(((i * 7) + 1) & (n - 1));
    }
    int64_t k = 0;
    for (int64_t s = 0; s < 20000000; ++s) {
        k = nxt[static_cast<size_t>(k)];
    }
    std::printf("%lld\n", static_cast<long long>(k));
    return 0;
}
