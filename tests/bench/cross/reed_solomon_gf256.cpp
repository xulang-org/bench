#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int K_DATA = 10;
constexpr int N_TOTAL = 14;
constexpr int SHARD_SZ = 2048;
constexpr int N_STRIPES = 64;

struct GF256 {
    std::array<int, 512> exp_tbl{};
    std::array<int, 256> log_tbl{};

    GF256() {
        int x = 1;
        for (int i = 0; i < 255; ++i) {
            exp_tbl[static_cast<size_t>(i)] = x;
            exp_tbl[static_cast<size_t>(i + 255)] = x;
            log_tbl[static_cast<size_t>(x)] = i;
            x <<= 1;
            if (x >= 256) x ^= 285;
        }
    }

    inline int mul(int a, int b) const {
        if (a == 0 || b == 0) return 0;
        return exp_tbl[static_cast<size_t>(log_tbl[static_cast<size_t>(a)] +
                                           log_tbl[static_cast<size_t>(b)])];
    }

    inline int inv(int a) const {
        return exp_tbl[static_cast<size_t>(255 - log_tbl[static_cast<size_t>(a)])];
    }
};

}  // namespace

int main() {
    const GF256 gf;

    std::array<int, N_TOTAL * K_DATA> enc_mat{};
    for (int r = 0; r < K_DATA; ++r) {
        enc_mat[static_cast<size_t>(r * K_DATA + r)] = 1;
    }
    for (int r = 0; r < 4; ++r) {
        for (int c = 0; c < K_DATA; ++c) {
            enc_mat[static_cast<size_t>((K_DATA + r) * K_DATA + c)] = gf.inv(r ^ (4 + c));
        }
    }

    std::vector<uint8_t> data(static_cast<size_t>(K_DATA * SHARD_SZ));
    std::vector<uint8_t> shards(static_cast<size_t>(N_TOTAL * SHARD_SZ));
    std::vector<uint8_t> rec(static_cast<size_t>(K_DATA * SHARD_SZ));

    std::array<int, 100> sub_mat{};
    std::array<int, 100> inv_mat{};
    std::array<int, 10> surv{};
    int64_t rng = 246813579;
    int64_t reconstructed_bytes = 0;
    int64_t ck = 0;

    for (int stripe = 0; stripe < N_STRIPES; ++stripe) {
        for (int i = 0; i < K_DATA * SHARD_SZ; ++i) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            auto v = static_cast<uint8_t>((rng >> 8) & 255);
            data[static_cast<size_t>(i)] = v;
            shards[static_cast<size_t>(i)] = v;
        }
        for (int p = 0; p < 4; ++p) {
            uint8_t* dst = shards.data() + (K_DATA + p) * SHARD_SZ;
            std::fill(dst, dst + SHARD_SZ, uint8_t{0});
            for (int c = 0; c < K_DATA; ++c) {
                int coef = enc_mat[static_cast<size_t>((K_DATA + p) * K_DATA + c)];
                if (coef != 0) {
                    int lc = gf.log_tbl[static_cast<size_t>(coef)];
                    const uint8_t* src = data.data() + c * SHARD_SZ;
                    for (int i = 0; i < SHARD_SZ; ++i) {
                        uint8_t d = src[i];
                        if (d != 0) {
                            dst[i] ^= static_cast<uint8_t>(
                                gf.exp_tbl[static_cast<size_t>(lc + gf.log_tbl[d])]);
                        }
                    }
                }
            }
        }

        int drop_start = (stripe * 3) % N_TOTAL;
        std::array<int, N_TOTAL> is_drop{};
        for (int d = 0; d < 4; ++d) {
            is_drop[static_cast<size_t>((drop_start + d) % N_TOTAL)] = 1;
        }
        int si = 0;
        for (int i = 0; i < N_TOTAL; ++i) {
            if (!is_drop[static_cast<size_t>(i)]) {
                surv[static_cast<size_t>(si++)] = i;
            }
        }

        for (int r = 0; r < K_DATA; ++r) {
            int sr = surv[static_cast<size_t>(r)];
            for (int c = 0; c < K_DATA; ++c) {
                auto idx = static_cast<size_t>(r * K_DATA + c);
                sub_mat[idx] = enc_mat[static_cast<size_t>(sr * K_DATA + c)];
                inv_mat[idx] = (r == c) ? 1 : 0;
            }
        }
        for (int col = 0; col < K_DATA; ++col) {
            int piv = col;
            while (piv < K_DATA && sub_mat[static_cast<size_t>(piv * K_DATA + col)] == 0) {
                ++piv;
            }
            if (piv != col) {
                for (int c = 0; c < K_DATA; ++c) {
                    auto i1 = static_cast<size_t>(col * K_DATA + c);
                    auto i2 = static_cast<size_t>(piv * K_DATA + c);
                    std::swap(sub_mat[i1], sub_mat[i2]);
                    std::swap(inv_mat[i1], inv_mat[i2]);
                }
            }
            int inv_p = gf.inv(sub_mat[static_cast<size_t>(col * K_DATA + col)]);
            for (int c = 0; c < K_DATA; ++c) {
                auto idx = static_cast<size_t>(col * K_DATA + c);
                sub_mat[idx] = gf.mul(sub_mat[idx], inv_p);
                inv_mat[idx] = gf.mul(inv_mat[idx], inv_p);
            }
            for (int r = 0; r < K_DATA; ++r) {
                if (r != col && sub_mat[static_cast<size_t>(r * K_DATA + col)] != 0) {
                    int fac = sub_mat[static_cast<size_t>(r * K_DATA + col)];
                    for (int c = 0; c < K_DATA; ++c) {
                        auto ir = static_cast<size_t>(r * K_DATA + c);
                        auto ic = static_cast<size_t>(col * K_DATA + c);
                        sub_mat[ir] ^= gf.mul(fac, sub_mat[ic]);
                        inv_mat[ir] ^= gf.mul(fac, inv_mat[ic]);
                    }
                }
            }
        }
        for (int r = 0; r < K_DATA; ++r) {
            uint8_t* dst = rec.data() + r * SHARD_SZ;
            std::fill(dst, dst + SHARD_SZ, uint8_t{0});
            for (int c = 0; c < K_DATA; ++c) {
                int coef = inv_mat[static_cast<size_t>(r * K_DATA + c)];
                if (coef != 0) {
                    int lc = gf.log_tbl[static_cast<size_t>(coef)];
                    const uint8_t* src = shards.data() + surv[static_cast<size_t>(c)] * SHARD_SZ;
                    for (int i = 0; i < SHARD_SZ; ++i) {
                        uint8_t sv = src[i];
                        if (sv != 0) {
                            dst[i] ^= static_cast<uint8_t>(
                                gf.exp_tbl[static_cast<size_t>(lc + gf.log_tbl[sv])]);
                        }
                    }
                }
            }
        }
        int64_t h = 0;
        for (int i = 0; i < K_DATA * SHARD_SZ; ++i) {
            auto ui = static_cast<size_t>(i);
            if (rec[ui] != data[ui]) {
                std::printf("-1\n");
                return 1;
            }
            if ((i & 31) == 0) {
                h = (h * 131 + rec[ui]) % MOD_V;
            }
        }
        reconstructed_bytes += K_DATA * SHARD_SZ;
        ck = (ck * 31 + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(reconstructed_bytes),
                static_cast<long long>(ck));
    return 0;
}
