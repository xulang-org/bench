#include <array>
#include <bit>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <string_view>

namespace {

constexpr std::array<uint32_t, 64> K = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u,
};

void sha256_transform(std::array<uint32_t, 8>& st, const uint8_t* blk) {
    std::array<uint32_t, 64> w{};
    for (int i = 0; i < 16; ++i) {
        w[i] = (static_cast<uint32_t>(blk[i * 4]) << 24) |
               (static_cast<uint32_t>(blk[i * 4 + 1]) << 16) |
               (static_cast<uint32_t>(blk[i * 4 + 2]) << 8) |
               static_cast<uint32_t>(blk[i * 4 + 3]);
    }
    for (int i = 16; i < 64; ++i) {
        const uint32_t s0 = std::rotr(w[i - 15], 7) ^ std::rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        const uint32_t s1 = std::rotr(w[i - 2], 17) ^ std::rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b = st[1], c = st[2], d = st[3];
    uint32_t e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        const uint32_t S1 = std::rotr(e, 6) ^ std::rotr(e, 11) ^ std::rotr(e, 25);
        const uint32_t ch = (e & f) ^ ((~e) & g);
        const uint32_t t1 = h + S1 + ch + K[i] + w[i];
        const uint32_t S0 = std::rotr(a, 2) ^ std::rotr(a, 13) ^ std::rotr(a, 22);
        const uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        const uint32_t t2 = S0 + maj;
        h = g;
        g = f;
        f = e;
        e = d + t1;
        d = c;
        c = b;
        b = a;
        a = t1 + t2;
    }
    st[0] += a;
    st[1] += b;
    st[2] += c;
    st[3] += d;
    st[4] += e;
    st[5] += f;
    st[6] += g;
    st[7] += h;
}

std::array<uint8_t, 32> sha256(const uint8_t* msg, size_t len) {
    std::array<uint32_t, 8> st = {
        0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
        0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u,
    };
    std::array<uint8_t, 64> blk{};
    size_t i = 0;
    while (i + 64 <= len) {
        sha256_transform(st, msg + i);
        i += 64;
    }
    const size_t rem = len - i;
    blk.fill(0);
    if (rem > 0) {
        std::memcpy(blk.data(), msg + i, rem);
    }
    blk[rem] = 0x80;
    const uint64_t bits = static_cast<uint64_t>(len) * 8;
    if (rem >= 56) {
        sha256_transform(st, blk.data());
        blk.fill(0);
    }
    for (int j = 0; j < 8; ++j) {
        blk[63 - j] = static_cast<uint8_t>(bits >> (8 * j));
    }
    sha256_transform(st, blk.data());

    std::array<uint8_t, 32> out{};
    for (int j = 0; j < 8; ++j) {
        out[j * 4] = static_cast<uint8_t>(st[j] >> 24);
        out[j * 4 + 1] = static_cast<uint8_t>(st[j] >> 16);
        out[j * 4 + 2] = static_cast<uint8_t>(st[j] >> 8);
        out[j * 4 + 3] = static_cast<uint8_t>(st[j]);
    }
    return out;
}

std::string hex32(const std::array<uint8_t, 32>& d) {
    static constexpr char kHex[] = "0123456789abcdef";
    std::string out(64, '\0');
    for (size_t i = 0; i < 32; ++i) {
        out[i * 2] = kHex[d[i] >> 4];
        out[i * 2 + 1] = kHex[d[i] & 15];
    }
    return out;
}

}  // namespace

int main() {
    constexpr std::string_view chunk = "The quick brown fox jumps over the lazy dog. 0123456789.";
    std::string body;
    body.reserve(chunk.size() * 1024);
    for (int i = 0; i < 1024; ++i) {
        body.append(chunk);
    }

    std::string hex = hex32(sha256(reinterpret_cast<const uint8_t*>(body.data()), body.size()));
    std::string cat;
    cat.resize(64 + body.size());
    std::memcpy(cat.data() + 64, body.data(), body.size());

    for (int r = 0; r < 4; ++r) {
        std::memcpy(cat.data(), hex.data(), 64);
        hex = hex32(sha256(reinterpret_cast<const uint8_t*>(cat.data()), cat.size()));
    }
    std::printf("%s\n", hex.c_str());
    return 0;
}
