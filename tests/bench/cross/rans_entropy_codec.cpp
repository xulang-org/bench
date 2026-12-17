#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int64_t PROB_BITS = 12;
constexpr int64_t PROB_SCALE = 4096;
constexpr int64_t RANS_L = 8388608;
constexpr int64_t NSYM = 64;

}  // namespace

int main() {
    std::array<int64_t, NSYM> raw_w{};
    std::array<int64_t, NSYM> freq{};
    std::array<int64_t, NSYM + 1> cdf{};
    std::array<int64_t, PROB_SCALE> sym_lut{};

    int64_t raw_sum = 0;
    for (int64_t s = 0; s < NSYM; ++s) {
        int64_t w = (6400 / (s + 4)) + 1;
        raw_w[static_cast<size_t>(s)] = w;
        raw_sum += w;
    }
    int64_t used = 0;
    for (size_t s = 0; s < NSYM; ++s) {
        int64_t f = (raw_w[s] * PROB_SCALE) / raw_sum;
        if (f < 1) f = 1;
        freq[s] = f;
        used += f;
    }
    freq[0] += PROB_SCALE - used;

    cdf[0] = 0;
    for (int64_t s = 0; s < NSYM; ++s) {
        auto us = static_cast<size_t>(s);
        int64_t c0 = cdf[us];
        int64_t c1 = c0 + freq[us];
        cdf[us + 1] = c1;
        for (int64_t k = c0; k < c1; ++k) {
            sym_lut[static_cast<size_t>(k)] = s;
        }
    }

    constexpr int64_t n = 65536;
    constexpr int64_t rounds = 20;
    std::vector<int64_t> src(static_cast<size_t>(n));
    std::vector<int64_t> dec(static_cast<size_t>(n));
    std::vector<uint8_t> out_bytes(static_cast<size_t>(n * 2 + 16));

    int64_t rng = 42198765;
    int64_t total_compressed = 0;
    int64_t ck = 0;
    for (int64_t r = 0; r < rounds; ++r) {
        for (int64_t i = 0; i < n; ++i) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t slot = (rng >> 10) & 4095;
            if ((i & 31) == 0) {
                src[static_cast<size_t>(i)] = (slot + r) & 63;
            } else {
                src[static_cast<size_t>(i)] = sym_lut[static_cast<size_t>(slot)];
            }
        }

        int64_t state = RANS_L;
        int64_t out_len = 0;
        for (int64_t i = n - 1; i >= 0; --i) {
            auto sym = static_cast<size_t>(src[static_cast<size_t>(i)]);
            int64_t fs = freq[sym];
            int64_t x_max = ((RANS_L >> PROB_BITS) << 8) * fs;
            while (state >= x_max) {
                out_bytes[static_cast<size_t>(out_len++)] = static_cast<uint8_t>(state & 255);
                state >>= 8;
            }
            state = (state / fs) * PROB_SCALE + cdf[sym] + (state % fs);
        }
        for (int fb = 0; fb < 4; ++fb) {
            out_bytes[static_cast<size_t>(out_len++)] = static_cast<uint8_t>(state & 255);
            state >>= 8;
        }
        total_compressed += out_len;

        int64_t pos = out_len;
        int64_t b3 = out_bytes[static_cast<size_t>(--pos)];
        int64_t b2 = out_bytes[static_cast<size_t>(--pos)];
        int64_t b1 = out_bytes[static_cast<size_t>(--pos)];
        int64_t b0 = out_bytes[static_cast<size_t>(--pos)];
        int64_t dstate = (b3 << 24) | (b2 << 16) | (b1 << 8) | b0;

        int64_t round_ck = 0;
        for (int64_t i = 0; i < n; ++i) {
            int64_t slot = dstate & 4095;
            int64_t sym = sym_lut[static_cast<size_t>(slot)];
            auto usym = static_cast<size_t>(sym);
            dec[static_cast<size_t>(i)] = sym;
            dstate = freq[usym] * (dstate >> PROB_BITS) + slot - cdf[usym];
            while (dstate < RANS_L) {
                dstate = (dstate << 8) | static_cast<int64_t>(out_bytes[static_cast<size_t>(--pos)]);
            }
            if (sym != src[static_cast<size_t>(i)]) return 2;
            round_ck = (round_ck * 31 + sym + 1) % MOD_V;
        }
        if (pos != 0 || dstate != RANS_L) return 3;
        ck = (ck * 131 + round_ck + out_len) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_compressed),
                static_cast<long long>(ck));
    return 0;
}
