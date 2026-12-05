#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int gf_exp[512];
static int gf_log[256];

static inline int gf_mul(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return gf_exp[gf_log[a] + gf_log[b]];
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int k = 10, n = 14, shard_sz = 2048, n_stripes = 64;

    int x = 1;
    for (int i = 0; i < 255; i++) {
        gf_exp[i] = gf_exp[i + 255] = x;
        gf_log[x] = i;
        x <<= 1;
        if (x >= 256) x ^= 285;
    }

    int enc_mat[14 * 10];
    memset(enc_mat, 0, sizeof(enc_mat));
    for (int r = 0; r < k; r++) enc_mat[r * k + r] = 1;
    for (int r = 0; r < 4; r++) {
        for (int c = 0; c < k; c++) {
            enc_mat[(k + r) * k + c] = gf_exp[255 - gf_log[r ^ (4 + c)]];
        }
    }

    uint8_t *data = (uint8_t *)malloc((size_t)(k * shard_sz));
    uint8_t *shards = (uint8_t *)malloc((size_t)(n * shard_sz));
    uint8_t *rec = (uint8_t *)malloc((size_t)(k * shard_sz));

    int sub_mat[100], inv_mat[100], surv[10];
    int64_t rng = 246813579;
    int64_t reconstructed_bytes = 0, ck = 0;

    for (int stripe = 0; stripe < n_stripes; stripe++) {
        for (int i = 0; i < k * shard_sz; i++) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            uint8_t v = (uint8_t)((rng >> 8) & 255);
            data[i] = v;
            shards[i] = v;
        }
        for (int p = 0; p < 4; p++) {
            uint8_t *dst = shards + (k + p) * shard_sz;
            memset(dst, 0, (size_t)shard_sz);
            for (int c = 0; c < k; c++) {
                int coef = enc_mat[(k + p) * k + c];
                if (coef) {
                    int lc = gf_log[coef];
                    const uint8_t *src = data + c * shard_sz;
                    for (int i = 0; i < shard_sz; i++) {
                        uint8_t d = src[i];
                        if (d) dst[i] ^= (uint8_t)gf_exp[lc + gf_log[d]];
                    }
                }
            }
        }
        int drop_start = (stripe * 3) % n;
        int is_drop[14] = {0};
        for (int d = 0; d < 4; d++) is_drop[(drop_start + d) % n] = 1;
        int si = 0;
        for (int i = 0; i < n; i++) if (!is_drop[i]) surv[si++] = i;

        for (int r = 0; r < k; r++) {
            int sr = surv[r];
            for (int c = 0; c < k; c++) {
                sub_mat[r * k + c] = enc_mat[sr * k + c];
                inv_mat[r * k + c] = (r == c) ? 1 : 0;
            }
        }
        for (int col = 0; col < k; col++) {
            int piv = col;
            while (piv < k && sub_mat[piv * k + col] == 0) piv++;
            if (piv != col) {
                for (int c = 0; c < k; c++) {
                    int t1 = sub_mat[col * k + c]; sub_mat[col * k + c] = sub_mat[piv * k + c]; sub_mat[piv * k + c] = t1;
                    int t2 = inv_mat[col * k + c]; inv_mat[col * k + c] = inv_mat[piv * k + c]; inv_mat[piv * k + c] = t2;
                }
            }
            int inv_p = gf_exp[255 - gf_log[sub_mat[col * k + col]]];
            for (int c = 0; c < k; c++) {
                sub_mat[col * k + c] = gf_mul(sub_mat[col * k + c], inv_p);
                inv_mat[col * k + c] = gf_mul(inv_mat[col * k + c], inv_p);
            }
            for (int r = 0; r < k; r++) {
                if (r != col && sub_mat[r * k + col] != 0) {
                    int fac = sub_mat[r * k + col];
                    for (int c = 0; c < k; c++) {
                        sub_mat[r * k + c] ^= gf_mul(fac, sub_mat[col * k + c]);
                        inv_mat[r * k + c] ^= gf_mul(fac, inv_mat[col * k + c]);
                    }
                }
            }
        }
        for (int r = 0; r < k; r++) {
            uint8_t *dst = rec + r * shard_sz;
            memset(dst, 0, (size_t)shard_sz);
            for (int c = 0; c < k; c++) {
                int coef = inv_mat[r * k + c];
                if (coef) {
                    int lc = gf_log[coef];
                    const uint8_t *src = shards + surv[c] * shard_sz;
                    for (int i = 0; i < shard_sz; i++) {
                        uint8_t sv = src[i];
                        if (sv) dst[i] ^= (uint8_t)gf_exp[lc + gf_log[sv]];
                    }
                }
            }
        }
        int64_t h = 0;
        for (int i = 0; i < k * shard_sz; i++) {
            if (rec[i] != data[i]) { printf("-1\n"); free(data); free(shards); free(rec); return 1; }
            if ((i & 31) == 0) h = (h * 131 + rec[i]) % mod_v;
        }
        reconstructed_bytes += k * shard_sz;
        ck = (ck * 31 + h) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", reconstructed_bytes, ck);
    free(data); free(shards); free(rec);
    return 0;
}
