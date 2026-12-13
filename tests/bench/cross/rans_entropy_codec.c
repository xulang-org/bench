#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t MOD_V = 1000000007;
    const int64_t PROB_BITS = 12;
    const int64_t PROB_SCALE = 4096;
    const int64_t RANS_L = 8388608;
    const int64_t NSYM = 64;

    int64_t raw_w[64];
    int64_t freq[64];
    int64_t cdf[65];
    int64_t sym_lut[4096];

    int64_t raw_sum = 0;
    int64_t s = 0;
    while (s < NSYM) {
        int64_t w = (6400 / (s + 4)) + 1;
        raw_w[s] = w;
        raw_sum += w;
        s += 1;
    }
    int64_t used = 0;
    s = 0;
    while (s < NSYM) {
        int64_t f = (raw_w[s] * PROB_SCALE) / raw_sum;
        if (f < 1) f = 1;
        freq[s] = f;
        used += f;
        s += 1;
    }
    freq[0] += PROB_SCALE - used;

    cdf[0] = 0;
    s = 0;
    while (s < NSYM) {
        int64_t c0 = cdf[s];
        int64_t c1 = c0 + freq[s];
        cdf[s + 1] = c1;
        int64_t k = c0;
        while (k < c1) {
            sym_lut[k] = s;
            k += 1;
        }
        s += 1;
    }

    const int64_t n = 65536;
    const int64_t rounds = 20;
    int64_t *src = (int64_t *)malloc((size_t)n * sizeof(int64_t));
    int64_t *dec = (int64_t *)malloc((size_t)n * sizeof(int64_t));
    uint8_t *out_bytes = (uint8_t *)malloc((size_t)(n * 2 + 16));
    if (!src || !dec || !out_bytes) return 1;

    int64_t rng = 42198765;
    int64_t total_compressed = 0;
    int64_t ck = 0;
    int64_t r = 0;
    while (r < rounds) {
        int64_t i = 0;
        while (i < n) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int64_t slot = (rng >> 10) & 4095;
            if ((i & 31) == 0) {
                src[i] = (slot + r) & 63;
            } else {
                src[i] = sym_lut[slot];
            }
            i += 1;
        }

        int64_t state = RANS_L;
        int64_t out_len = 0;
        i = n - 1;
        while (i >= 0) {
            int64_t sym = src[i];
            int64_t fs = freq[sym];
            int64_t x_max = ((RANS_L >> PROB_BITS) << 8) * fs;
            while (state >= x_max) {
                out_bytes[out_len] = (uint8_t)(state & 255);
                out_len += 1;
                state >>= 8;
            }
            state = (state / fs) * PROB_SCALE + cdf[sym] + (state % fs);
            i -= 1;
        }
        int64_t fb = 0;
        while (fb < 4) {
            out_bytes[out_len] = (uint8_t)(state & 255);
            out_len += 1;
            state >>= 8;
            fb += 1;
        }
        total_compressed += out_len;

        int64_t pos = out_len;
        pos -= 1; int64_t b3 = out_bytes[pos];
        pos -= 1; int64_t b2 = out_bytes[pos];
        pos -= 1; int64_t b1 = out_bytes[pos];
        pos -= 1; int64_t b0 = out_bytes[pos];
        int64_t dstate = (b3 << 24) | (b2 << 16) | (b1 << 8) | b0;

        int64_t round_ck = 0;
        i = 0;
        while (i < n) {
            int64_t slot = dstate & 4095;
            int64_t sym = sym_lut[slot];
            dec[i] = sym;
            dstate = freq[sym] * (dstate >> PROB_BITS) + slot - cdf[sym];
            while (dstate < RANS_L) {
                pos -= 1;
                dstate = (dstate << 8) | (int64_t)out_bytes[pos];
            }
            if (sym != src[i]) return 2;
            round_ck = (round_ck * 31 + sym + 1) % MOD_V;
            i += 1;
        }
        if (pos != 0 || dstate != RANS_L) return 3;
        ck = (ck * 131 + round_ck + out_len) % MOD_V;
        r += 1;
    }

    printf("%lld\n%lld\n", (long long)total_compressed, (long long)ck);
    free(src);
    free(dec);
    free(out_bytes);
    return 0;
}
