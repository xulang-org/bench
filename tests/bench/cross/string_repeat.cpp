#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <string_view>

#if defined(_MSC_VER)
#include <intrin.h>
#endif

namespace {

inline void black_box(const std::string& s) {
#if defined(_MSC_VER)
    volatile const char* p = s.data();
    (void)p;
    _ReadWriteBarrier();
#else
    asm volatile("" : : "r"(s.data()), "r"(s.size()) : "memory");
#endif
}

}  // namespace

int main() {
    constexpr std::string_view seed = "alpha,beta,gamma,delta;omega,phi,chi;lambda,mu,nu";
    const size_t width = seed.size();
    int64_t total = 0;
    for (int i = 0; i < 25000; ++i) {
        const size_t n = width * static_cast<size_t>(384 + (i & 1));
        std::string out;
        out.resize(n);
        std::memcpy(out.data(), seed.data(), width);
        size_t filled = width;
        while (filled < n) {
            const size_t chunk = std::min(n - filled, filled);
            std::memcpy(out.data() + filled, out.data(), chunk);
            filled += chunk;
        }
        black_box(out);
        total += static_cast<int64_t>(out.size()) + static_cast<unsigned char>(out[100]);
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
