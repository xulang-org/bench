#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int64_t n_rules = 64;
    const int64_t vocab = 256 + n_rules;
    int64_t left_tok[64], right_tok[64];
    const int64_t seeds_l[32] = {116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61};
    const int64_t seeds_r[32] = {104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32};

    int64_t *pair_rank = (int64_t *)malloc((size_t)(vocab * vocab) * sizeof(int64_t));
    for (int64_t i = 0; i < vocab * vocab; i++) pair_rank[i] = -1;

    int64_t rng = 13572468LL;
    for (int64_t i = 0; i < n_rules; i++) {
        int64_t l, r;
        if (i < 32) {
            l = seeds_l[i];
            r = seeds_r[i];
        } else {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            l = 256 + (rng % i);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            if ((rng & 1) == 0) {
                r = 97 + ((rng >> 4) % 26);
            } else {
                r = 256 + ((rng >> 4) % i);
            }
        }
        while (pair_rank[l * vocab + r] != -1) {
            r = (r + 1) % (256 + i);
            if (r < 32) r = 32;
        }
        left_tok[i] = l;
        right_tok[i] = r;
        pair_rank[l * vocab + r] = i;
    }

    const int64_t n_bytes = 2048;
    const char *words_str = "the internet and one resting for compiler data : 001020, state. ";
    int64_t corpus[2048], buf[2048], next_buf[2048], dec[2048], stk[2048];
    for (int64_t i = 0; i < n_bytes; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        if ((rng % 5) != 0) {
            corpus[i] = (unsigned char)words_str[i & 63];
        } else {
            corpus[i] = 97 + ((rng >> 8) % 26);
        }
    }

    int64_t total_tokens = 0, ck = 0;
    for (int64_t rep = 0; rep < 120; rep++) {
        for (int64_t i = 0; i < n_bytes; i++) {
            int64_t b = corpus[(i + rep * 17) & (n_bytes - 1)];
            if ((i & 31) == 0) b = 97 + ((b + rep) % 26);
            buf[i] = b;
        }
        int64_t blen = n_bytes;
        while (blen >= 2) {
            int64_t best_rank = 999999, best_l = -1, best_r = -1;
            for (int64_t i = 0; i < blen - 1; i++) {
                int64_t rk = pair_rank[buf[i] * vocab + buf[i + 1]];
                if (rk >= 0 && rk < best_rank) {
                    best_rank = rk;
                    best_l = buf[i];
                    best_r = buf[i + 1];
                }
            }
            if (best_rank == 999999) break;
            int64_t merged = 256 + best_rank;
            int64_t nlen = 0, i = 0;
            while (i < blen) {
                if (i + 1 < blen && buf[i] == best_l && buf[i + 1] == best_r) {
                    next_buf[nlen++] = merged;
                    i += 2;
                } else {
                    next_buf[nlen++] = buf[i++];
                }
            }
            for (int64_t j = 0; j < nlen; j++) buf[j] = next_buf[j];
            blen = nlen;
        }
        total_tokens += blen;
        int64_t dlen = 0;
        for (int64_t i = 0; i < blen; i++) {
            int64_t sp = 1;
            stk[0] = buf[i];
            while (sp > 0) {
                int64_t t = stk[--sp];
                if (t < 256) {
                    dec[dlen++] = t;
                } else {
                    int64_t ri = t - 256;
                    stk[sp] = right_tok[ri];
                    stk[sp + 1] = left_tok[ri];
                    sp += 2;
                }
            }
        }
        if (dlen != n_bytes) { free(pair_rank); return 1; }
        for (int64_t i = 0; i < n_bytes; i++) {
            int64_t orig = corpus[(i + rep * 17) & (n_bytes - 1)];
            if ((i & 31) == 0) orig = 97 + ((orig + rep) % 26);
            if (dec[i] != orig) { free(pair_rank); return 1; }
        }
        int64_t h = blen;
        for (int64_t i = 0; i < blen; i++) h = (h * 131 + buf[i]) % mod_v;
        ck = (ck * 31 + h) % mod_v;
    }
    free(pair_rank);
    printf("%" PRId64 "\n%" PRId64 "\n", total_tokens, ck);
    return 0;
}
