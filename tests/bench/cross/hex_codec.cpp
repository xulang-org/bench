#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

namespace {

constexpr char kHexDigits[] = "0123456789abcdef";

inline int hex_val(char c) noexcept {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

}  // namespace

int main() {
    constexpr std::string_view base =
        "The quick brown fox jumps over the lazy dog 0123456789 ABCDEFGHIJKLMNOP";
    const size_t payload_len = base.size() * 8;
    std::string payload;
    payload.reserve(payload_len);
    for (int i = 0; i < 8; ++i) {
        payload.append(base);
    }

    int64_t total = 0;
    std::string enc(payload_len * 2, '\0');
    std::string dec(payload_len, '\0');

    for (int i = 0; i < 25000; ++i) {
        for (size_t j = 0; j < payload_len; ++j) {
            const uint8_t c = static_cast<uint8_t>(payload[j]);
            enc[2 * j] = kHexDigits[c >> 4];
            enc[2 * j + 1] = kHexDigits[c & 0xF];
        }

        for (size_t j = 0; j < payload_len; ++j) {
            const int hi = hex_val(enc[2 * j]);
            const int lo = hex_val(enc[2 * j + 1]);
            dec[j] = static_cast<char>((hi << 4) | lo);
        }

        total += static_cast<int64_t>(enc.size() + dec.size());
        if (i == 0) {
            total += static_cast<uint8_t>(dec[0]) + static_cast<uint8_t>(dec.back());
        }
    }

    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
