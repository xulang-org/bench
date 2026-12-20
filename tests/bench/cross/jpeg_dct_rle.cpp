#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int w = 256;
    constexpr int h = 256;
    constexpr int blocks_x = 32;
    constexpr int blocks_y = 32;

    constexpr std::array<int64_t, 64> qmat = {
        16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
        14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
        18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
        49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99
    };
    constexpr std::array<int, 64> zigzag = {
        0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
        12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63
    };
    constexpr std::array<int64_t, 64> dct_c = {
        362, 362, 362, 362, 362, 362, 362, 362,
        502, 426, 284, 100, -100, -284, -426, -502,
        473, 196, -196, -473, -473, -196, 196, 473,
        426, -100, -502, -284, 284, 502, 100, -426,
        362, -362, -362, 362, 362, -362, -362, 362,
        284, -502, 100, 426, -426, -100, 502, -284,
        196, -473, 473, -196, -196, 473, -473, 196,
        100, -284, 426, -502, 502, -426, 284, -100
    };

    std::vector<int64_t> img(static_cast<size_t>(w * h));
    uint64_t rng = 66778899ULL;
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            img[static_cast<size_t>(y * w + x)] =
                (((x * 3 + y * 5) >> 2) + static_cast<int64_t>(rng & 31ULL)) & 255;
        }
    }

    std::array<int64_t, 64> tmp{};
    std::array<int64_t, 64> coef{};
    std::array<int64_t, 64> zz{};
    std::array<int64_t, 64> recon{};
    int64_t total_rle_tokens = 0;
    int64_t ck = 0;

    for (int64_t pass = 0; pass < 16; ++pass) {
        int64_t prev_dc = 0;
        for (int by = 0; by < blocks_y; ++by) {
            for (int bx = 0; bx < blocks_x; ++bx) {
                int base_y = by * 8;
                int base_x = bx * 8;
                for (int u = 0; u < 8; ++u) {
                    int cu_off = u * 8;
                    for (int col = 0; col < 8; ++col) {
                        int64_t sum = 0;
                        for (int r = 0; r < 8; ++r) {
                            sum += dct_c[static_cast<size_t>(cu_off + r)] *
                                   (img[static_cast<size_t>((base_y + r) * w + base_x + col)] - 128 + pass);
                        }
                        tmp[static_cast<size_t>(u * 8 + col)] = sum / 1024;
                    }
                }
                for (int u = 0; u < 8; ++u) {
                    for (int v = 0; v < 8; ++v) {
                        int cv_off = v * 8;
                        int64_t sum = 0;
                        for (int col = 0; col < 8; ++col) {
                            sum += tmp[static_cast<size_t>(u * 8 + col)] *
                                   dct_c[static_cast<size_t>(cv_off + col)];
                        }
                        int64_t val = sum / 1024;
                        int64_t q = qmat[static_cast<size_t>(u * 8 + v)];
                        coef[static_cast<size_t>(u * 8 + v)] =
                            (val >= 0) ? ((val + q / 2) / q) : (-((-val + q / 2) / q));
                    }
                }
                for (int i = 0; i < 64; ++i) {
                    zz[static_cast<size_t>(i)] = coef[static_cast<size_t>(zigzag[static_cast<size_t>(i)])];
                }
                int64_t dc_diff = zz[0] - prev_dc;
                prev_dc = zz[0];
                int64_t bh = static_cast<int64_t>(static_cast<uint64_t>(dc_diff) & 65535ULL);
                ++total_rle_tokens;
                int last_nz = 63;
                while (last_nz > 0 && zz[static_cast<size_t>(last_nz)] == 0) --last_nz;
                int64_t zeros = 0;
                for (int i = 1; i <= last_nz; ++i) {
                    int64_t zv = zz[static_cast<size_t>(i)];
                    if (zv == 0) {
                        ++zeros;
                        if (zeros == 16) {
                            ++total_rle_tokens;
                            bh = (bh * 33 + 240) % mod_v;
                            zeros = 0;
                        }
                    } else {
                        ++total_rle_tokens;
                        bh = (bh * 33 + (zeros << 8) +
                              static_cast<int64_t>(static_cast<uint64_t>(zv) & 255ULL)) % mod_v;
                        zeros = 0;
                    }
                }
                if (last_nz < 63) ++total_rle_tokens;

                for (int i = 0; i < 64; ++i) {
                    coef[static_cast<size_t>(i)] *= qmat[static_cast<size_t>(i)];
                }
                for (int r = 0; r < 8; ++r) {
                    for (int v = 0; v < 8; ++v) {
                        int64_t sum = 0;
                        for (int u = 0; u < 8; ++u) {
                            sum += dct_c[static_cast<size_t>(u * 8 + r)] *
                                   coef[static_cast<size_t>(u * 8 + v)];
                        }
                        tmp[static_cast<size_t>(r * 8 + v)] = sum / 1024;
                    }
                }
                for (int r = 0; r < 8; ++r) {
                    for (int c = 0; c < 8; ++c) {
                        int64_t sum = 0;
                        for (int v = 0; v < 8; ++v) {
                            sum += tmp[static_cast<size_t>(r * 8 + v)] *
                                   dct_c[static_cast<size_t>(v * 8 + c)];
                        }
                        int64_t px = (sum / 1024) + 128;
                        if (px < 0) px = 0;
                        else if (px > 255) px = 255;
                        recon[static_cast<size_t>(r * 8 + c)] = px;
                    }
                }
                ck = (ck * 31 + bh + recon[0] + recon[63]) % mod_v;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_rle_tokens), static_cast<long long>(ck));
    return 0;
}
