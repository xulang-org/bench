#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int w = 256, h = 256, npix = w * h, nbytes = npix * 4;
    int64_t *src = (int64_t *)malloc((size_t)nbytes * sizeof(int64_t));
    int64_t *dec = (int64_t *)malloc((size_t)nbytes * sizeof(int64_t));
    int64_t *enc = (int64_t *)malloc((size_t)(14 + npix * 5 + 8) * sizeof(int64_t));

    int64_t rng = 77889901LL;
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            int idx = (y * w + x) * 4;
            if (y >= 40 && y < 100 && x >= 32 && x < 160) {
                int64_t band = (x >> 4) & 3;
                src[idx] = 40 + band * 20;
                src[idx + 1] = 120 + band * 15;
                src[idx + 2] = 200 - band * 10;
                src[idx + 3] = 255;
            } else if (y >= 110 && y < 200) {
                src[idx] = (x + y) & 255;
                src[idx + 1] = (x * 2 + y) & 255;
                src[idx + 2] = (y * 2 + (x >> 1)) & 255;
                src[idx + 3] = 255;
            } else {
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                src[idx] = (x ^ (rng >> 8)) & 255;
                src[idx + 1] = (y ^ (rng >> 12)) & 255;
                src[idx + 2] = ((x + y) ^ (rng >> 16)) & 255;
                src[idx + 3] = ((rng & 7) == 0) ? (128 + ((rng >> 4) & 127)) : 255;
            }
        }
    }

    int64_t idx_r[64], idx_g[64], idx_b[64], idx_a[64];
    int64_t total_encoded = 0, ck = 0;
    for (int64_t pass = 0; pass < 16; pass++) {
        for (int i = 0; i < nbytes; i++) src[i] = (src[i] + ((i + pass) & 1)) & 255;

        enc[0] = 113; enc[1] = 111; enc[2] = 105; enc[3] = 102;
        enc[4] = 0; enc[5] = 0; enc[6] = 1; enc[7] = 0;
        enc[8] = 0; enc[9] = 0; enc[10] = 1; enc[11] = 0;
        enc[12] = 4; enc[13] = 0;
        int ep = 14;

        for (int i = 0; i < 64; i++) idx_r[i] = idx_g[i] = idx_b[i] = idx_a[i] = 0;
        int64_t pr = 0, pg = 0, pb = 0, pa = 255, run = 0;

        for (int p = 0; p < npix; p++) {
            int off = p * 4;
            int64_t r = src[off], g = src[off + 1], b = src[off + 2], a = src[off + 3];
            if (r == pr && g == pg && b == pb && a == pa) {
                run++;
                if (run == 62 || p == npix - 1) {
                    enc[ep++] = 192 | (run - 1);
                    run = 0;
                }
            } else {
                if (run > 0) {
                    enc[ep++] = 192 | (run - 1);
                    run = 0;
                }
                int64_t hp = (r * 3 + g * 5 + b * 7 + a * 11) & 63;
                if (idx_r[hp] == r && idx_g[hp] == g && idx_b[hp] == b && idx_a[hp] == a) {
                    enc[ep++] = hp;
                } else {
                    idx_r[hp] = r; idx_g[hp] = g; idx_b[hp] = b; idx_a[hp] = a;
                    if (a == pa) {
                        int64_t vr = r - pr; if (vr > 127) vr -= 256; else if (vr < -128) vr += 256;
                        int64_t vg = g - pg; if (vg > 127) vg -= 256; else if (vg < -128) vg += 256;
                        int64_t vb = b - pb; if (vb > 127) vb -= 256; else if (vb < -128) vb += 256;
                        int64_t vg_r = vr - vg, vg_b = vb - vg;
                        if (vr > -3 && vr < 2 && vg > -3 && vg < 2 && vb > -3 && vb < 2) {
                            enc[ep++] = 64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2);
                        } else if (vg_r > -9 && vg_r < 8 && vg > -33 && vg < 32 && vg_b > -9 && vg_b < 8) {
                            enc[ep++] = 128 | (vg + 32);
                            enc[ep++] = ((vg_r + 8) << 4) | (vg_b + 8);
                        } else {
                            enc[ep++] = 254; enc[ep++] = r; enc[ep++] = g; enc[ep++] = b;
                        }
                    } else {
                        enc[ep++] = 255; enc[ep++] = r; enc[ep++] = g; enc[ep++] = b; enc[ep++] = a;
                    }
                }
            }
            pr = r; pg = g; pb = b; pa = a;
        }
        for (int i = 0; i < 7; i++) enc[ep + i] = 0;
        enc[ep + 7] = 1;
        ep += 8;
        total_encoded += ep;

        for (int i = 0; i < 64; i++) idx_r[i] = idx_g[i] = idx_b[i] = idx_a[i] = 0;
        int dp = 14, end_lim = ep - 8;
        int64_t r = 0, g = 0, b = 0, a = 255;
        run = 0;
        for (int p = 0; p < npix; p++) {
            if (run > 0) {
                run--;
            } else if (dp < end_lim) {
                int64_t b1 = enc[dp++];
                if (b1 == 254) {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; dp += 3;
                } else if (b1 == 255) {
                    r = enc[dp]; g = enc[dp + 1]; b = enc[dp + 2]; a = enc[dp + 3]; dp += 4;
                } else {
                    int64_t tag = b1 & 192;
                    if (tag == 0) {
                        r = idx_r[b1]; g = idx_g[b1]; b = idx_b[b1]; a = idx_a[b1];
                    } else if (tag == 64) {
                        r = (r + ((b1 >> 4) & 3) - 2) & 255;
                        g = (g + ((b1 >> 2) & 3) - 2) & 255;
                        b = (b + (b1 & 3) - 2) & 255;
                    } else if (tag == 128) {
                        int64_t b2 = enc[dp++];
                        int64_t vg = (b1 & 63) - 32;
                        r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255;
                        g = (g + vg) & 255;
                        b = (b + vg - 8 + (b2 & 15)) & 255;
                    } else {
                        run = b1 & 63;
                    }
                }
                int64_t hp = (r * 3 + g * 5 + b * 7 + a * 11) & 63;
                idx_r[hp] = r; idx_g[hp] = g; idx_b[hp] = b; idx_a[hp] = a;
            }
            int off = p * 4;
            dec[off] = r; dec[off + 1] = g; dec[off + 2] = b; dec[off + 3] = a;
        }

        int64_t h_sum = ep;
        for (int i = 0; i < nbytes; i++) {
            if (dec[i] != src[i]) { free(src); free(dec); free(enc); return 1; }
            if ((i & 15) == 0) h_sum = (h_sum * 131 + dec[i]) % mod_v;
        }
        ck = (ck * 31 + h_sum) % mod_v;
    }

    free(src); free(dec); free(enc);
    printf("%" PRId64 "\n%" PRId64 "\n", total_encoded, ck);
    return 0;
}
