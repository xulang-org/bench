#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int w = 256, h = 256, blocks_x = 32, blocks_y = 32;
    const int64_t qmat[64] = {
        16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
        14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
        18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
        49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99
    };
    const int zigzag[64] = {
        0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63
    };
    const int64_t dct_c[64] = {
        362, 362, 362, 362, 362, 362, 362, 362,
        502, 426, 284, 100, -100, -284, -426, -502,
        473, 196, -196, -473, -473, -196, 196, 473,
        426, -100, -502, -284, 284, 502, 100, -426,
        362, -362, -362, 362, 362, -362, -362, 362,
        284, -502, 100, 426, -426, -100, 502, -284,
        196, -473, 473, -196, -196, 473, -473, 196,
        100, -284, 426, -502, 502, -426, 284, -100
    };

    int64_t *img = (int64_t *)malloc((size_t)(w * h) * sizeof(int64_t));
    int64_t rng = 66778899LL;
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            img[y * w + x] = (((x * 3 + y * 5) >> 2) + (rng & 31)) & 255;
        }
    }

    int64_t tmp[64], coef[64], zz[64], recon[64];
    int64_t total_rle_tokens = 0, ck = 0;
    for (int64_t pass = 0; pass < 16; pass++) {
        int64_t prev_dc = 0;
        for (int by = 0; by < blocks_y; by++) {
            for (int bx = 0; bx < blocks_x; bx++) {
                int base_y = by * 8, base_x = bx * 8;
                for (int u = 0; u < 8; u++) {
                    int cu_off = u * 8;
                    for (int col = 0; col < 8; col++) {
                        int64_t sum = 0;
                        for (int r = 0; r < 8; r++) {
                            sum += dct_c[cu_off + r] * (img[(base_y + r) * w + base_x + col] - 128 + pass);
                        }
                        tmp[u * 8 + col] = sum / 1024;
                    }
                }
                for (int u = 0; u < 8; u++) {
                    for (int v = 0; v < 8; v++) {
                        int cv_off = v * 8;
                        int64_t sum = 0;
                        for (int col = 0; col < 8; col++) sum += tmp[u * 8 + col] * dct_c[cv_off + col];
                        int64_t val = sum / 1024;
                        int64_t q = qmat[u * 8 + v];
                        coef[u * 8 + v] = (val >= 0) ? ((val + q / 2) / q) : (-((-val + q / 2) / q));
                    }
                }
                for (int i = 0; i < 64; i++) zz[i] = coef[zigzag[i]];
                int64_t dc_diff = zz[0] - prev_dc;
                prev_dc = zz[0];
                int64_t bh = dc_diff & 65535;
                total_rle_tokens++;
                int last_nz = 63;
                while (last_nz > 0 && zz[last_nz] == 0) last_nz--;
                int64_t zeros = 0;
                for (int i = 1; i <= last_nz; i++) {
                    if (zz[i] == 0) {
                        zeros++;
                        if (zeros == 16) {
                            total_rle_tokens++;
                            bh = (bh * 33 + 240) % mod_v;
                            zeros = 0;
                        }
                    } else {
                        total_rle_tokens++;
                        bh = (bh * 33 + (zeros << 8) + (zz[i] & 255)) % mod_v;
                        zeros = 0;
                    }
                }
                if (last_nz < 63) total_rle_tokens++;
                for (int i = 0; i < 64; i++) coef[i] *= qmat[i];
                for (int r = 0; r < 8; r++) {
                    for (int v = 0; v < 8; v++) {
                        int64_t sum = 0;
                        for (int u = 0; u < 8; u++) sum += dct_c[u * 8 + r] * coef[u * 8 + v];
                        tmp[r * 8 + v] = sum / 1024;
                    }
                }
                for (int r = 0; r < 8; r++) {
                    for (int c = 0; c < 8; c++) {
                        int64_t sum = 0;
                        for (int v = 0; v < 8; v++) sum += tmp[r * 8 + v] * dct_c[v * 8 + c];
                        int64_t px = (sum / 1024) + 128;
                        if (px < 0) px = 0; else if (px > 255) px = 255;
                        recon[r * 8 + c] = px;
                    }
                }
                ck = (ck * 31 + bh + recon[0] + recon[63]) % mod_v;
            }
        }
    }
    free(img);
    printf("%" PRId64 "\n%" PRId64 "\n", total_rle_tokens, ck);
    return 0;
}
