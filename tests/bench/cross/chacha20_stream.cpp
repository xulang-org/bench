#include <array>
#include <bit>
#include <cstdint>
#include <cstdio>

static inline void qr(std::array<uint32_t, 16>& s, int a, int b, int c, int d) {
    s[a] += s[b]; s[d] = std::rotl(s[d] ^ s[a], 16);
    s[c] += s[d]; s[b] = std::rotl(s[b] ^ s[c], 12);
    s[a] += s[b]; s[d] = std::rotl(s[d] ^ s[a], 8);
    s[c] += s[d]; s[b] = std::rotl(s[b] ^ s[c], 7);
}

int main() {
    std::array<uint32_t, 16> s{};
    std::array<uint32_t, 8> key{};
    for (int i = 0; i < 8; i++) {
        key[i] = static_cast<uint32_t>(static_cast<int64_t>(i) * 16843009LL);
    }
    constexpr uint32_t nonce0 = 305419896;
    constexpr uint32_t nonce1 = 2596069104U;
    constexpr uint32_t nonce2 = 267246505;

    constexpr int rounds = 30000;
    uint32_t total_sum = 0;
    for (int block = 0; block < rounds; block++) {
        s[0] = 1634760805;
        s[1] = 857760878;
        s[2] = 2036477234;
        s[3] = 1797285236;
        for (int k = 0; k < 8; k++) {
            s[4 + k] = key[k] + static_cast<uint32_t>(block);
        }
        s[12] = static_cast<uint32_t>(block);
        s[13] = nonce0;
        s[14] = nonce1;
        s[15] = nonce2;

        for (int r = 0; r < 10; r++) {
            qr(s, 0, 4, 8, 12);
            qr(s, 1, 5, 9, 13);
            qr(s, 2, 6, 10, 14);
            qr(s, 3, 7, 11, 15);
            qr(s, 0, 5, 10, 15);
            qr(s, 1, 6, 11, 12);
            qr(s, 2, 7, 8, 13);
            qr(s, 3, 4, 9, 14);
        }
        total_sum += s[0] + s[5] + s[10] + s[15];
    }
    std::printf("%u\n", total_sum);
    return 0;
}
