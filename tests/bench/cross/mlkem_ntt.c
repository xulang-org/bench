#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int bitrev7(int x) {
    int r = 0;
    for (int i = 0; i < 7; i++) r = (r << 1) | ((x >> i) & 1);
    return r;
}

static inline int mod_q(int a) {
    int r = a % 3329;
    return r < 0 ? r + 3329 : r;
}

static void ntt_fwd(int *a, const int *zetas) {
    int k = 1;
    for (int len = 128; len >= 2; len >>= 1) {
        for (int start = 0; start < 256; start += len * 2) {
            int z = zetas[k++];
            for (int j = start; j < start + len; j++) {
                int t = (z * a[j + len]) % 3329;
                int u = a[j];
                int hi = u + t; if (hi >= 3329) hi -= 3329;
                int lo = u - t; if (lo < 0) lo += 3329;
                a[j] = hi;
                a[j + len] = lo;
            }
        }
    }
}

static void ntt_inv(int *a, const int *zetas) {
    int k = 127;
    for (int len = 2; len <= 128; len <<= 1) {
        for (int start = 0; start < 256; start += len * 2) {
            int z = zetas[k--];
            for (int j = start; j < start + len; j++) {
                int t = a[j];
                int sum = t + a[j + len]; if (sum >= 3329) sum -= 3329;
                int diff = a[j + len] - t; if (diff < 0) diff += 3329;
                a[j] = sum;
                a[j + len] = (z * diff) % 3329;
            }
        }
    }
    for (int j = 0; j < 256; j++) a[j] = (a[j] * 3303) % 3329;
}

static void basemul_acc(int *r, const int *a, const int *b, const int *zetas) {
    for (int i = 0; i < 64; i++) {
        int z = zetas[64 + i];
        int i0 = i * 4;
        int a0 = a[i0], a1 = a[i0 + 1], b0 = b[i0], b1 = b[i0 + 1];
        r[i0] = (r[i0] + (a0 * b0 + ((a1 * b1) % 3329) * z) % 3329) % 3329;
        r[i0 + 1] = (r[i0 + 1] + (a0 * b1 + a1 * b0) % 3329) % 3329;
        int i1 = i0 + 2;
        int a2 = a[i1], a3 = a[i1 + 1], b2 = b[i1], b3 = b[i1 + 1];
        r[i1] = (r[i1] + (a2 * b2 + ((a3 * b3) % 3329) * (3329 - z)) % 3329) % 3329;
        r[i1 + 1] = (r[i1 + 1] + (a2 * b3 + a3 * b2) % 3329) % 3329;
    }
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int q = 3329, k_dim = 3, rounds = 800;
    int pow_z[128], zetas[128];
    int cur = 1;
    for (int i = 0; i < 128; i++) { pow_z[i] = cur; cur = (cur * 17) % q; }
    for (int i = 0; i < 128; i++) zetas[i] = pow_z[bitrev7(i)];

    int mat_a[3 * 3 * 256], vec_s[3 * 256], vec_e[3 * 256], vec_t[3 * 256];
    int64_t rng = 654321987;
    for (int i = 0; i < k_dim * k_dim * 256; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        mat_a[i] = (int)((rng >> 8) % q);
    }

    int64_t coeff_sum = 0, ck = 0;
    for (int rd = 0; rd < rounds; rd++) {
        for (int i = 0; i < k_dim * 256; i++) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_s[i] = mod_q((int)(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            rng = (rng * 1103515245 + 12345) & 2147483647;
            vec_e[i] = mod_q((int)(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            vec_t[i] = 0;
        }
        for (int r = 0; r < k_dim; r++) ntt_fwd(vec_s + r * 256, zetas);
        for (int r = 0; r < k_dim; r++) {
            for (int c = 0; c < k_dim; c++) basemul_acc(vec_t + r * 256, mat_a + (r * k_dim + c) * 256, vec_s + c * 256, zetas);
            ntt_inv(vec_t + r * 256, zetas);
            for (int i = 0; i < 256; i++) vec_t[r * 256 + i] = (vec_t[r * 256 + i] + vec_e[r * 256 + i]) % q;
        }
        int64_t h = 0;
        for (int i = 0; i < k_dim * 256; i++) {
            coeff_sum += vec_t[i];
            if ((i & 15) == 0) h = (h * 131 + vec_t[i]) % mod_v;
        }
        mat_a[(rd * 17) % (k_dim * k_dim * 256)] = (vec_t[0] + vec_t[255]) % q;
        ck = (ck * 31 + h) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", coeff_sum, ck);
    return 0;
}
