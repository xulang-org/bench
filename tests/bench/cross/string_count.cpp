#include <array>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

int main() {
    std::array<std::string, 32> pool;
    for (int64_t si = 0; si < 32; ++si) {
        const size_t n = static_cast<size_t>(8 + si % 24);
        pool[static_cast<size_t>(si)].resize(n);
        for (size_t j = 0; j < n; ++j) {
            pool[static_cast<size_t>(si)][j] = static_cast<char>(97 + (static_cast<int64_t>(j) + si) % 3);
        }
    }

    uint64_t state = 1;
    int64_t total = 0;
    for (int64_t i = 0; i < 1000000; ++i) {
        state = (state * 1103515245ULL + 12345ULL) & 2147483647ULL;
        const size_t idx = static_cast<size_t>((state >> 16) & 31ULL);
        const char needle = static_cast<char>(97 + ((state >> 8) & 1ULL));
        const std::string_view s = pool[idx];
        int64_t count = 0;
        for (char ch : s) {
            if (ch == needle) {
                ++count;
            }
        }
        total += count;
    }

    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
