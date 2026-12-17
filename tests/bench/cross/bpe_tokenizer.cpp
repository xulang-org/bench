#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int64_t n_rules = 64;
    constexpr int64_t vocab = 256 + n_rules;

    std::array<int64_t, 64> left_tok{};
    std::array<int64_t, 64> right_tok{};
    constexpr std::array<int64_t, 32> seeds_l = {
        116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99,
        112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61
    };
    constexpr std::array<int64_t, 32> seeds_r = {
        104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111,
        114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32
    };

    std::vector<int64_t> pair_rank(static_cast<size_t>(vocab * vocab), -1);

    uint64_t rng = 13572468ULL;
    for (int64_t i = 0; i < n_rules; ++i) {
        int64_t l = 0;
        int64_t r = 0;
        if (i < 32) {
            l = seeds_l[static_cast<size_t>(i)];
            r = seeds_r[static_cast<size_t>(i)];
        } else {
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            l = 256 + static_cast<int64_t>(rng % static_cast<uint64_t>(i));
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            if ((rng & 1ULL) == 0) {
                r = 97 + static_cast<int64_t>((rng >> 4) % 26ULL);
            } else {
                r = 256 + static_cast<int64_t>((rng >> 4) % static_cast<uint64_t>(i));
            }
        }
        while (pair_rank[static_cast<size_t>(l * vocab + r)] != -1) {
            r = (r + 1) % (256 + i);
            if (r < 32) r = 32;
        }
        left_tok[static_cast<size_t>(i)] = l;
        right_tok[static_cast<size_t>(i)] = r;
        pair_rank[static_cast<size_t>(l * vocab + r)] = i;
    }

    constexpr int64_t n_bytes = 2048;
    constexpr std::string_view words_str =
        "the internet and one resting for compiler data : 001020, state. ";
    std::array<int64_t, 2048> corpus{};
    std::array<int64_t, 2048> buf{};
    std::array<int64_t, 2048> next_buf{};
    std::array<int64_t, 2048> dec{};
    std::array<int64_t, 2048> stk{};

    for (int64_t i = 0; i < n_bytes; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        if ((rng % 5ULL) != 0) {
            corpus[static_cast<size_t>(i)] =
                static_cast<unsigned char>(words_str[static_cast<size_t>(i & 63)]);
        } else {
            corpus[static_cast<size_t>(i)] = 97 + static_cast<int64_t>((rng >> 8) % 26ULL);
        }
    }

    int64_t total_tokens = 0;
    int64_t ck = 0;
    for (int64_t rep = 0; rep < 120; ++rep) {
        for (int64_t i = 0; i < n_bytes; ++i) {
            int64_t b = corpus[static_cast<size_t>((i + rep * 17) & (n_bytes - 1))];
            if ((i & 31) == 0) b = 97 + ((b + rep) % 26);
            buf[static_cast<size_t>(i)] = b;
        }
        int64_t blen = n_bytes;
        while (blen >= 2) {
            int64_t best_rank = 999999;
            int64_t best_l = -1;
            int64_t best_r = -1;
            for (int64_t i = 0; i < blen - 1; ++i) {
                int64_t rk = pair_rank[static_cast<size_t>(
                    buf[static_cast<size_t>(i)] * vocab + buf[static_cast<size_t>(i + 1)])];
                if (rk >= 0 && rk < best_rank) {
                    best_rank = rk;
                    best_l = buf[static_cast<size_t>(i)];
                    best_r = buf[static_cast<size_t>(i + 1)];
                }
            }
            if (best_rank == 999999) break;
            int64_t merged = 256 + best_rank;
            int64_t nlen = 0;
            int64_t i = 0;
            while (i < blen) {
                if (i + 1 < blen && buf[static_cast<size_t>(i)] == best_l &&
                    buf[static_cast<size_t>(i + 1)] == best_r) {
                    next_buf[static_cast<size_t>(nlen++)] = merged;
                    i += 2;
                } else {
                    next_buf[static_cast<size_t>(nlen++)] = buf[static_cast<size_t>(i++)];
                }
            }
            std::copy_n(next_buf.begin(), static_cast<size_t>(nlen), buf.begin());
            blen = nlen;
        }
        total_tokens += blen;

        int64_t dlen = 0;
        for (int64_t i = 0; i < blen; ++i) {
            int64_t sp = 1;
            stk[0] = buf[static_cast<size_t>(i)];
            while (sp > 0) {
                int64_t t = stk[static_cast<size_t>(--sp)];
                if (t < 256) {
                    dec[static_cast<size_t>(dlen++)] = t;
                } else {
                    int64_t ri = t - 256;
                    stk[static_cast<size_t>(sp)] = right_tok[static_cast<size_t>(ri)];
                    stk[static_cast<size_t>(sp + 1)] = left_tok[static_cast<size_t>(ri)];
                    sp += 2;
                }
            }
        }
        if (dlen != n_bytes) return 1;
        for (int64_t i = 0; i < n_bytes; ++i) {
            int64_t orig = corpus[static_cast<size_t>((i + rep * 17) & (n_bytes - 1))];
            if ((i & 31) == 0) orig = 97 + ((orig + rep) % 26);
            if (dec[static_cast<size_t>(i)] != orig) return 1;
        }
        int64_t h = blen;
        for (int64_t i = 0; i < blen; ++i) {
            h = (h * 131 + buf[static_cast<size_t>(i)]) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_tokens), static_cast<long long>(ck));
    return 0;
}
