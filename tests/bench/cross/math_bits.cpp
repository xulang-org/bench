#include <bit>
#include <cstdint>
#include <cstdio>

#if defined(_MSC_VER)
#include <cstdlib>
#endif

namespace {

inline uint64_t bswap64(uint64_t v) noexcept {
#if defined(_MSC_VER)
    return _byteswap_uint64(v);
#else
    return __builtin_bswap64(v);
#endif
}

constexpr uint64_t bitreverse64(uint64_t v) noexcept {
#if defined(__clang__)
    return __builtin_bitreverse64(v);
#else
    v = ((v & 0x5555555555555555ULL) << 1) | ((v >> 1) & 0x5555555555555555ULL);
    v = ((v & 0x3333333333333333ULL) << 2) | ((v >> 2) & 0x3333333333333333ULL);
    v = ((v & 0x0f0f0f0f0f0f0f0fULL) << 4) | ((v >> 4) & 0x0f0f0f0f0f0f0f0fULL);
    v = ((v & 0x00ff00ff00ff00ffULL) << 8) | ((v >> 8) & 0x00ff00ff00ff00ffULL);
    v = ((v & 0x0000ffff0000ffffULL) << 16) | ((v >> 16) & 0x0000ffff0000ffffULL);
    return (v << 32) | (v >> 32);
#endif
}

}  // namespace

int main() {
    uint64_t x = UINT64_C(0x123456789abcdef0);
    uint64_t sum = 0;
    for (uint64_t i = 0; i < 5000000; ++i) {
        x = std::rotl(x ^ i, 13);
        const uint64_t lz = static_cast<uint64_t>(std::countl_zero(x));
        sum += 64 - lz;
        sum += lz;
        sum += static_cast<uint64_t>(std::countr_zero(x));
        sum += static_cast<uint64_t>(std::popcount(x));
        x = bswap64(x);
        sum ^= bitreverse64(x);
    }
    std::printf("%lld\n", static_cast<long long>(static_cast<int64_t>(sum)));
    return 0;
}
