#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr size_t n = 100000;
    std::vector<uint8_t> data(n);
    uint64_t seed = 123456789;
    for (size_t i = 0; i < n; ++i) {
        seed = (seed * 1103515245ULL + 12345ULL) & 0x7FFFFFFFULL;
        data[i] = static_cast<uint8_t>(seed & 255);
    }

    constexpr uint32_t poly = 0xEDB88320u;
    uint64_t total = 0;
    for (int round = 0; round < 20; ++round) {
        uint32_t crc = 0xFFFFFFFFu;
        for (uint8_t b : data) {
            crc ^= b;
            for (int bit = 0; bit < 8; ++bit) {
                if ((crc & 1u) != 0) {
                    crc = (crc >> 1) ^ poly;
                } else {
                    crc >>= 1;
                }
            }
        }
        total += static_cast<uint64_t>(crc ^ 0xFFFFFFFFu);
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
