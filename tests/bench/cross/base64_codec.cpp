#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

namespace {

constexpr char kB64Table[] =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

inline int b64_val(char c) noexcept {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '+') return 62;
    if (c == '/') return 63;
    return -1;
}

}  // namespace

int main() {
    constexpr std::string_view base =
        "The quick brown fox jumps over the lazy dog 0123456789 ABCDEFGHIJKLMNOP";
    const size_t payload_len = base.size() * 6;
    std::string payload;
    payload.reserve(payload_len);
    for (int i = 0; i < 6; ++i) {
        payload.append(base);
    }

    const size_t enc_len = (payload_len + 2) / 3 * 4;
    std::string enc(enc_len, '\0');
    std::string dec(payload_len, '\0');

    int64_t total = 0;
    for (int i = 0; i < 15000; ++i) {
        size_t di = 0;
        for (size_t si = 0; si < payload_len; si += 3) {
            const uint32_t b0 = static_cast<uint8_t>(payload[si]);
            const uint32_t b1 = static_cast<uint8_t>(payload[si + 1]);
            const uint32_t b2 = static_cast<uint8_t>(payload[si + 2]);
            const uint32_t triple = (b0 << 16) | (b1 << 8) | b2;
            enc[di++] = kB64Table[(triple >> 18) & 0x3Fu];
            enc[di++] = kB64Table[(triple >> 12) & 0x3Fu];
            enc[di++] = kB64Table[(triple >> 6) & 0x3Fu];
            enc[di++] = kB64Table[triple & 0x3Fu];
        }

        size_t out_i = 0;
        for (size_t si = 0; si < enc_len; si += 4) {
            const uint32_t v0 = static_cast<uint32_t>(b64_val(enc[si]));
            const uint32_t v1 = static_cast<uint32_t>(b64_val(enc[si + 1]));
            const uint32_t v2 = static_cast<uint32_t>(b64_val(enc[si + 2]));
            const uint32_t v3 = static_cast<uint32_t>(b64_val(enc[si + 3]));
            const uint32_t triple = (v0 << 18) | (v1 << 12) | (v2 << 6) | v3;
            dec[out_i++] = static_cast<char>((triple >> 16) & 0xFFu);
            dec[out_i++] = static_cast<char>((triple >> 8) & 0xFFu);
            dec[out_i++] = static_cast<char>(triple & 0xFFu);
        }

        total += static_cast<int64_t>(enc_len) + static_cast<int64_t>(out_i);
        if (i == 0) {
            total += static_cast<uint8_t>(dec[0]) + static_cast<uint8_t>(dec[out_i - 1]);
        }
    }

    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
