#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int w = 256;
    constexpr int h = 256;
    constexpr int npix = w * h;
    constexpr int nbytes = npix * 4;

    std::vector<int64_t> src(static_cast<size_t>(nbytes));
    std::vector<int64_t> dec(static_cast<size_t>(nbytes));
    std::vector<int64_t> enc(static_cast<size_t>(14 + npix * 5 + 8));

    uint64_t rng = 77889901ULL;
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            size_t idx = static_cast<size_t>((y * w + x) * 4);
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
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                src[idx] = (x ^ static_cast<int64_t>(rng >> 8)) & 255;
                src[idx + 1] = (y ^ static_cast<int64_t>(rng >> 12)) & 255;
                src[idx + 2] = ((x + y) ^ static_cast<int64_t>(rng >> 16)) & 255;
                src[idx + 3] = ((rng & 7ULL) == 0) ? (128 + static_cast<int64_t>((rng >> 4) & 127ULL)) : 255;
            }
        }
    }

    std::array<int64_t, 64> idx_r{};
    std::array<int64_t, 64> idx_g{};
    std::array<int64_t, 64> idx_b{};
    std::array<int64_t, 64> idx_a{};
    int64_t total_encoded = 0;
    int64_t ck = 0;

    for (int64_t pass = 0; pass < 16; ++pass) {
        for (int i = 0; i < nbytes; ++i) {
            src[static_cast<size_t>(i)] = (src[static_cast<size_t>(i)] + ((i + pass) & 1)) & 255;
        }

        enc[0] = 113; enc[1] = 111; enc[2] = 105; enc[3] = 102;
        enc[4] = 0; enc[5] = 0; enc[6] = 1; enc[7] = 0;
        enc[8] = 0; enc[9] = 0; enc[10] = 1; enc[11] = 0;
        enc[12] = 4; enc[13] = 0;
        int ep = 14;

        idx_r.fill(0);
        idx_g.fill(0);
        idx_b.fill(0);
        idx_a.fill(0);
        int64_t pr = 0;
        int64_t pg = 0;
        int64_t pb = 0;
        int64_t pa = 255;
        int64_t run = 0;

        for (int p = 0; p < npix; ++p) {
            size_t off = static_cast<size_t>(p * 4);
            int64_t r = src[off];
            int64_t g = src[off + 1];
            int64_t b = src[off + 2];
            int64_t a = src[off + 3];
            if (r == pr && g == pg && b == pb && a == pa) {
                ++run;
                if (run == 62 || p == npix - 1) {
                    enc[static_cast<size_t>(ep++)] = 192 | (run - 1);
                    run = 0;
                }
            } else {
                if (run > 0) {
                    enc[static_cast<size_t>(ep++)] = 192 | (run - 1);
                    run = 0;
                }
                size_t hp = static_cast<size_t>((r * 3 + g * 5 + b * 7 + a * 11) & 63);
                if (idx_r[hp] == r && idx_g[hp] == g && idx_b[hp] == b && idx_a[hp] == a) {
                    enc[static_cast<size_t>(ep++)] = static_cast<int64_t>(hp);
                } else {
                    idx_r[hp] = r;
                    idx_g[hp] = g;
                    idx_b[hp] = b;
                    idx_a[hp] = a;
                    if (a == pa) {
                        int64_t vr = r - pr;
                        if (vr > 127) vr -= 256;
                        else if (vr < -128) vr += 256;
                        int64_t vg = g - pg;
                        if (vg > 127) vg -= 256;
                        else if (vg < -128) vg += 256;
                        int64_t vb = b - pb;
                        if (vb > 127) vb -= 256;
                        else if (vb < -128) vb += 256;
                        int64_t vg_r = vr - vg;
                        int64_t vg_b = vb - vg;
                        if (vr > -3 && vr < 2 && vg > -3 && vg < 2 && vb > -3 && vb < 2) {
                            enc[static_cast<size_t>(ep++)] =
                                64 | ((vr + 2) << 4) | ((vg + 2) << 2) | (vb + 2);
                        } else if (vg_r > -9 && vg_r < 8 && vg > -33 && vg < 32 && vg_b > -9 && vg_b < 8) {
                            enc[static_cast<size_t>(ep++)] = 128 | (vg + 32);
                            enc[static_cast<size_t>(ep++)] = ((vg_r + 8) << 4) | (vg_b + 8);
                        } else {
                            enc[static_cast<size_t>(ep++)] = 254;
                            enc[static_cast<size_t>(ep++)] = r;
                            enc[static_cast<size_t>(ep++)] = g;
                            enc[static_cast<size_t>(ep++)] = b;
                        }
                    } else {
                        enc[static_cast<size_t>(ep++)] = 255;
                        enc[static_cast<size_t>(ep++)] = r;
                        enc[static_cast<size_t>(ep++)] = g;
                        enc[static_cast<size_t>(ep++)] = b;
                        enc[static_cast<size_t>(ep++)] = a;
                    }
                }
            }
            pr = r;
            pg = g;
            pb = b;
            pa = a;
        }

        for (int i = 0; i < 7; ++i) enc[static_cast<size_t>(ep + i)] = 0;
        enc[static_cast<size_t>(ep + 7)] = 1;
        ep += 8;
        total_encoded += ep;

        idx_r.fill(0);
        idx_g.fill(0);
        idx_b.fill(0);
        idx_a.fill(0);
        int dp = 14;
        int end_lim = ep - 8;
        int64_t r = 0;
        int64_t g = 0;
        int64_t b = 0;
        int64_t a = 255;
        run = 0;

        for (int p = 0; p < npix; ++p) {
            if (run > 0) {
                --run;
            } else if (dp < end_lim) {
                int64_t b1 = enc[static_cast<size_t>(dp++)];
                if (b1 == 254) {
                    r = enc[static_cast<size_t>(dp)];
                    g = enc[static_cast<size_t>(dp + 1)];
                    b = enc[static_cast<size_t>(dp + 2)];
                    dp += 3;
                } else if (b1 == 255) {
                    r = enc[static_cast<size_t>(dp)];
                    g = enc[static_cast<size_t>(dp + 1)];
                    b = enc[static_cast<size_t>(dp + 2)];
                    a = enc[static_cast<size_t>(dp + 3)];
                    dp += 4;
                } else {
                    int64_t tag = b1 & 192;
                    if (tag == 0) {
                        size_t idx = static_cast<size_t>(b1);
                        r = idx_r[idx];
                        g = idx_g[idx];
                        b = idx_b[idx];
                        a = idx_a[idx];
                    } else if (tag == 64) {
                        r = (r + ((b1 >> 4) & 3) - 2) & 255;
                        g = (g + ((b1 >> 2) & 3) - 2) & 255;
                        b = (b + (b1 & 3) - 2) & 255;
                    } else if (tag == 128) {
                        int64_t b2 = enc[static_cast<size_t>(dp++)];
                        int64_t vg = (b1 & 63) - 32;
                        r = (r + vg - 8 + ((b2 >> 4) & 15)) & 255;
                        g = (g + vg) & 255;
                        b = (b + vg - 8 + (b2 & 15)) & 255;
                    } else {
                        run = b1 & 63;
                    }
                }
                size_t hp = static_cast<size_t>((r * 3 + g * 5 + b * 7 + a * 11) & 63);
                idx_r[hp] = r;
                idx_g[hp] = g;
                idx_b[hp] = b;
                idx_a[hp] = a;
            }
            size_t off = static_cast<size_t>(p * 4);
            dec[off] = r;
            dec[off + 1] = g;
            dec[off + 2] = b;
            dec[off + 3] = a;
        }

        int64_t h_sum = ep;
        for (int i = 0; i < nbytes; ++i) {
            if (dec[static_cast<size_t>(i)] != src[static_cast<size_t>(i)]) return 1;
            if ((i & 15) == 0) h_sum = (h_sum * 131 + dec[static_cast<size_t>(i)]) % mod_v;
        }
        ck = (ck * 31 + h_sum) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_encoded), static_cast<long long>(ck));
    return 0;
}
