#include <array>
#include <bit>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <string_view>

namespace {

inline void ff(uint32_t& a, uint32_t b, uint32_t c, uint32_t d, uint32_t xk, int s, uint32_t t) noexcept {
    a += ((b & c) | ((~b) & d)) + xk + t;
    a = std::rotl(a, s) + b;
}

inline void gg(uint32_t& a, uint32_t b, uint32_t c, uint32_t d, uint32_t xk, int s, uint32_t t) noexcept {
    a += ((b & d) | (c & (~d))) + xk + t;
    a = std::rotl(a, s) + b;
}

inline void hh(uint32_t& a, uint32_t b, uint32_t c, uint32_t d, uint32_t xk, int s, uint32_t t) noexcept {
    a += (b ^ c ^ d) + xk + t;
    a = std::rotl(a, s) + b;
}

inline void ii(uint32_t& a, uint32_t b, uint32_t c, uint32_t d, uint32_t xk, int s, uint32_t t) noexcept {
    a += (c ^ (b | (~d))) + xk + t;
    a = std::rotl(a, s) + b;
}

void md5_step(std::array<uint32_t, 4>& state, const uint8_t* block) noexcept {
    uint32_t a = state[0], b = state[1], c = state[2], d = state[3];
    std::array<uint32_t, 16> x{};
    for (int i = 0; i < 16; ++i) {
        x[i] = static_cast<uint32_t>(block[i * 4]) |
               (static_cast<uint32_t>(block[i * 4 + 1]) << 8) |
               (static_cast<uint32_t>(block[i * 4 + 2]) << 16) |
               (static_cast<uint32_t>(block[i * 4 + 3]) << 24);
    }

    ff(a, b, c, d, x[ 0],  7, 0xd76aa478u); ff(d, a, b, c, x[ 1], 12, 0xe8c7b756u);
    ff(c, d, a, b, x[ 2], 17, 0x242070dbu); ff(b, c, d, a, x[ 3], 22, 0xc1bdceeeu);
    ff(a, b, c, d, x[ 4],  7, 0xf57c0fafu); ff(d, a, b, c, x[ 5], 12, 0x4787c62au);
    ff(c, d, a, b, x[ 6], 17, 0xa8304613u); ff(b, c, d, a, x[ 7], 22, 0xfd469501u);
    ff(a, b, c, d, x[ 8],  7, 0x698098d8u); ff(d, a, b, c, x[ 9], 12, 0x8b44f7afu);
    ff(c, d, a, b, x[10], 17, 0xffff5bb1u); ff(b, c, d, a, x[11], 22, 0x895cd7beu);
    ff(a, b, c, d, x[12],  7, 0x6b901122u); ff(d, a, b, c, x[13], 12, 0xfd987193u);
    ff(c, d, a, b, x[14], 17, 0xa679438eu); ff(b, c, d, a, x[15], 22, 0x49b40821u);

    gg(a, b, c, d, x[ 1],  5, 0xf61e2562u); gg(d, a, b, c, x[ 6],  9, 0xc040b340u);
    gg(c, d, a, b, x[11], 14, 0x265e5a51u); gg(b, c, d, a, x[ 0], 20, 0xe9b6c7aau);
    gg(a, b, c, d, x[ 5],  5, 0xd62f105du); gg(d, a, b, c, x[10],  9, 0x02441453u);
    gg(c, d, a, b, x[15], 14, 0xd8a1e681u); gg(b, c, d, a, x[ 4], 20, 0xe7d3fbc8u);
    gg(a, b, c, d, x[ 9],  5, 0x21e1cde6u); gg(d, a, b, c, x[14],  9, 0xc33707d6u);
    gg(c, d, a, b, x[ 3], 14, 0xf4d50d87u); gg(b, c, d, a, x[ 8], 20, 0x455a14edu);
    gg(a, b, c, d, x[13],  5, 0xa9e3e905u); gg(d, a, b, c, x[ 2],  9, 0xfcefa3f8u);
    gg(c, d, a, b, x[ 7], 14, 0x676f02d9u); gg(b, c, d, a, x[12], 20, 0x8d2a4c8au);

    hh(a, b, c, d, x[ 5],  4, 0xfffa3942u); hh(d, a, b, c, x[ 8], 11, 0x8771f681u);
    hh(c, d, a, b, x[11], 16, 0x6d9d6122u); hh(b, c, d, a, x[14], 23, 0xfde5380cu);
    hh(a, b, c, d, x[ 1],  4, 0xa4beea44u); hh(d, a, b, c, x[ 4], 11, 0x4bdecfa9u);
    hh(c, d, a, b, x[ 7], 16, 0xf6bb4b60u); hh(b, c, d, a, x[10], 23, 0xbebfbc70u);
    hh(a, b, c, d, x[13],  4, 0x289b7ec6u); hh(d, a, b, c, x[ 0], 11, 0xeaa127fau);
    hh(c, d, a, b, x[ 3], 16, 0xd4ef3085u); hh(b, c, d, a, x[ 6], 23, 0x04881d05u);
    hh(a, b, c, d, x[ 9],  4, 0xd9d4d039u); hh(d, a, b, c, x[12], 11, 0xe6db99e5u);
    hh(c, d, a, b, x[15], 16, 0x1fa27cf8u); hh(b, c, d, a, x[ 2], 23, 0xc4ac5665u);

    ii(a, b, c, d, x[ 0],  6, 0xf4292244u); ii(d, a, b, c, x[ 7], 10, 0x432aff97u);
    ii(c, d, a, b, x[14], 15, 0xab9423a7u); ii(b, c, d, a, x[ 5], 21, 0xfc93a039u);
    ii(a, b, c, d, x[12],  6, 0x655b59c3u); ii(d, a, b, c, x[ 3], 10, 0x8f0ccc92u);
    ii(c, d, a, b, x[10], 15, 0xffeff47du); ii(b, c, d, a, x[ 1], 21, 0x85845dd1u);
    ii(a, b, c, d, x[ 8],  6, 0x6fa87e4fu); ii(d, a, b, c, x[15], 10, 0xfe2ce6e0u);
    ii(c, d, a, b, x[ 6], 15, 0xa3014314u); ii(b, c, d, a, x[13], 21, 0x4e0811a1u);
    ii(a, b, c, d, x[ 4],  6, 0xf7537e82u); ii(d, a, b, c, x[11], 10, 0xbd3af235u);
    ii(c, d, a, b, x[ 2], 15, 0x2ad7d2bbu); ii(b, c, d, a, x[ 9], 21, 0xeb86d391u);

    state[0] += a;
    state[1] += b;
    state[2] += c;
    state[3] += d;
}

void md5_sum(std::string_view msg, std::string& out_hex) {
    std::array<uint32_t, 4> state = {0x67452301u, 0xefcdab89u, 0x98badcfeu, 0x10325476u};
    const uint64_t bit_len = static_cast<uint64_t>(msg.size()) * 8;
    const size_t padded_len = ((msg.size() + 8) / 64 + 1) * 64;
    std::array<uint8_t, 128> buf{};
    std::memcpy(buf.data(), msg.data(), msg.size());
    buf[msg.size()] = 0x80;
    for (int i = 0; i < 8; ++i) {
        buf[padded_len - 8 + static_cast<size_t>(i)] = static_cast<uint8_t>(bit_len >> (8 * i));
    }

    for (size_t i = 0; i < padded_len; i += 64) {
        md5_step(state, buf.data() + i);
    }

    static constexpr char kHexDigits[] = "0123456789abcdef";
    out_hex.resize(32);
    for (size_t i = 0; i < 4; ++i) {
        const uint32_t v = state[i];
        out_hex[i * 8 + 0] = kHexDigits[(v >> 4) & 0xFu];
        out_hex[i * 8 + 1] = kHexDigits[v & 0xFu];
        out_hex[i * 8 + 2] = kHexDigits[(v >> 12) & 0xFu];
        out_hex[i * 8 + 3] = kHexDigits[(v >> 8) & 0xFu];
        out_hex[i * 8 + 4] = kHexDigits[(v >> 20) & 0xFu];
        out_hex[i * 8 + 5] = kHexDigits[(v >> 16) & 0xFu];
        out_hex[i * 8 + 6] = kHexDigits[(v >> 28) & 0xFu];
        out_hex[i * 8 + 7] = kHexDigits[(v >> 24) & 0xFu];
    }
}

}  // namespace

int main() {
    std::string h = "The quick brown fox jumps over the lazy dog";
    for (int i = 0; i < 100000; ++i) {
        md5_sum(h, h);
    }
    std::printf("%s\n", h.c_str());
    return 0;
}
