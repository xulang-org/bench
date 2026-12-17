#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N = 16384;
constexpr int N_OCC = (N / 64) + 1;
constexpr int N_QUERIES = 40000;

}  // namespace

int main() {
    std::vector<int32_t> text(N);
    std::vector<int32_t> sa(N);
    std::vector<int32_t> rk(N);
    std::vector<int32_t> tmp_sa(N);
    std::vector<int32_t> tmp_rk(N);
    std::vector<int32_t> cnt(N, 0);
    std::vector<int32_t> bwt(N);
    std::vector<int32_t> occ(static_cast<size_t>(N_OCC * 5), 0);

    int64_t rng = 112233445;
    for (int i = 0; i < N - 1; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        if ((i & 31) < 16) {
            text[static_cast<size_t>(i)] = 1 + static_cast<int32_t>(((i >> 1) + (rng & 1)) & 3);
        } else {
            text[static_cast<size_t>(i)] = 1 + static_cast<int32_t>((rng >> 8) & 3);
        }
    }
    text[N - 1] = 0;

    for (int i = 0; i < N; ++i) {
        auto ui = static_cast<size_t>(i);
        sa[ui] = i;
        rk[ui] = text[ui];
    }

    int k = 1;
    int alpha = 5;
    while (k < N) {
        int p = 0;
        for (int i = N - k; i < N; ++i) {
            tmp_sa[static_cast<size_t>(p++)] = i;
        }
        for (int i = 0; i < N; ++i) {
            if (sa[static_cast<size_t>(i)] >= k) {
                tmp_sa[static_cast<size_t>(p++)] = sa[static_cast<size_t>(i)] - k;
            }
        }
        std::fill(cnt.begin(), cnt.begin() + alpha, 0);
        for (int i = 0; i < N; ++i) {
            cnt[static_cast<size_t>(rk[static_cast<size_t>(tmp_sa[static_cast<size_t>(i)])])]++;
        }
        for (int i = 1; i < alpha; ++i) {
            cnt[static_cast<size_t>(i)] += cnt[static_cast<size_t>(i - 1)];
        }
        for (int i = N - 1; i >= 0; --i) {
            int32_t s = tmp_sa[static_cast<size_t>(i)];
            int32_t c = rk[static_cast<size_t>(s)];
            cnt[static_cast<size_t>(c)]--;
            sa[static_cast<size_t>(cnt[static_cast<size_t>(c)])] = s;
        }
        tmp_rk[static_cast<size_t>(sa[0])] = 0;
        int classes = 1;
        for (int i = 1; i < N; ++i) {
            int32_t cur = sa[static_cast<size_t>(i)];
            int32_t prev = sa[static_cast<size_t>(i - 1)];
            int32_t cur2 = (cur + k < N) ? rk[static_cast<size_t>(cur + k)] : -1;
            int32_t prev2 = (prev + k < N) ? rk[static_cast<size_t>(prev + k)] : -1;
            if (rk[static_cast<size_t>(cur)] != rk[static_cast<size_t>(prev)] || cur2 != prev2) {
                ++classes;
            }
            tmp_rk[static_cast<size_t>(cur)] = classes - 1;
        }
        rk.swap(tmp_rk);
        alpha = classes;
        if (alpha == N) break;
        k *= 2;
    }

    std::array<int32_t, 6> c_tbl{};
    for (int i = 0; i < N; ++i) {
        int32_t s = sa[static_cast<size_t>(i)];
        int32_t ch = (s == 0) ? text[N - 1] : text[static_cast<size_t>(s - 1)];
        bwt[static_cast<size_t>(i)] = ch;
        c_tbl[static_cast<size_t>(ch + 1)]++;
    }
    for (size_t i = 1; i < 6; ++i) {
        c_tbl[i] += c_tbl[i - 1];
    }

    std::array<int32_t, 5> running{};
    for (int i = 0; i < N; ++i) {
        if ((i & 63) == 0) {
            size_t blk = static_cast<size_t>((i >> 6) * 5);
            for (size_t s = 0; s < 5; ++s) {
                occ[blk + s] = running[s];
            }
        }
        running[static_cast<size_t>(bwt[static_cast<size_t>(i)])]++;
    }
    size_t blk_end = static_cast<size_t>((N >> 6) * 5);
    for (size_t s = 0; s < 5; ++s) {
        occ[blk_end + s] = running[s];
    }

    std::array<int32_t, 16> pat{};
    int64_t total_matches = 0;
    int64_t ck = 0;
    for (int qi = 0; qi < N_QUERIES; ++qi) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int plen = 8 + static_cast<int>((rng >> 8) % 9);
        if ((qi & 3) != 0) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int start = static_cast<int>(rng % (N - 1 - plen));
            for (int i = 0; i < plen; ++i) {
                pat[static_cast<size_t>(i)] = text[static_cast<size_t>(start + i)];
            }
            if ((qi & 7) == 0) {
                auto mid = static_cast<size_t>(plen / 2);
                pat[mid] = 1 + ((pat[mid] + 1) & 3);
            }
        } else {
            for (int i = 0; i < plen; ++i) {
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                pat[static_cast<size_t>(i)] = 1 + static_cast<int32_t>((rng >> 8) & 3);
            }
        }
        int lo = 0;
        int hi = N;
        for (int pi = plen - 1; pi >= 0 && lo < hi; --pi) {
            int ch = pat[static_cast<size_t>(pi)];
            int cnt_l = occ[static_cast<size_t>((lo >> 6) * 5 + ch)];
            for (int idx = lo - (lo & 63); idx < lo; ++idx) {
                if (bwt[static_cast<size_t>(idx)] == ch) ++cnt_l;
            }
            int cnt_h = occ[static_cast<size_t>((hi >> 6) * 5 + ch)];
            for (int idx = hi - (hi & 63); idx < hi; ++idx) {
                if (bwt[static_cast<size_t>(idx)] == ch) ++cnt_h;
            }
            lo = c_tbl[static_cast<size_t>(ch)] + cnt_l;
            hi = c_tbl[static_cast<size_t>(ch)] + cnt_h;
        }
        int64_t matches = hi - lo;
        if (matches > 0) {
            total_matches += matches;
            ck = (ck * 31 + matches * 17 + sa[static_cast<size_t>(lo)]) % MOD_V;
        } else {
            ck = (ck * 31 + 1) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_matches),
                static_cast<long long>(ck));
    return 0;
}
