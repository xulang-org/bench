#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

class BloomFilter {
public:
    explicit BloomFilter(uint64_t num_bits)
        : bits_(static_cast<size_t>(num_bits / 64), 0), mask_(num_bits - 1) {}

    void add(int64_t val) {
        const uint64_t uval = static_cast<uint64_t>(val);
        const uint64_t h1 = (uval * 1103515245ULL + 12345ULL) & 2147483647ULL;
        const uint64_t h2 = (uval * 1664525ULL + 1013904223ULL) & 2147483647ULL;
        for (uint64_t i = 0; i < 4; ++i) {
            const uint64_t bit = (h1 + i * h2) & mask_;
            bits_[static_cast<size_t>(bit >> 6)] |= (1ULL << (bit & 63ULL));
        }
    }

    bool contains(int64_t val) const {
        const uint64_t uval = static_cast<uint64_t>(val);
        const uint64_t h1 = (uval * 1103515245ULL + 12345ULL) & 2147483647ULL;
        const uint64_t h2 = (uval * 1664525ULL + 1013904223ULL) & 2147483647ULL;
        for (uint64_t i = 0; i < 4; ++i) {
            const uint64_t bit = (h1 + i * h2) & mask_;
            if ((bits_[static_cast<size_t>(bit >> 6)] & (1ULL << (bit & 63ULL))) == 0) {
                return false;
            }
        }
        return true;
    }

private:
    std::vector<uint64_t> bits_;
    uint64_t mask_ = 0;
};

}  // namespace

int main() {
    BloomFilter bf(1048576);
    int64_t seed = 123456789;

    for (int i = 0; i < 200000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        bf.add(seed);
    }

    int64_t checksum = 0;
    for (int i = 0; i < 2000000; ++i) {
        seed = (seed * 1664525 + 1013904223) % 2147483647;
        if (bf.contains(seed)) {
            checksum = (checksum * 31 + seed) % 1000000007;
        }
    }

    std::printf("%lld\n", static_cast<long long>(checksum));
    return 0;
}
