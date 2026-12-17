#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N_PAIRS = 120;
constexpr int SEQ_LEN = 256;
constexpr int64_t MATCH_S = 3;
constexpr int64_t MISMATCH_S = -2;
constexpr int64_t GAP_OPEN = -5;
constexpr int64_t GAP_EXT = -1;

}  // namespace

int main() {
    std::array<int64_t, SEQ_LEN> seq_a{};
    std::array<int64_t, SEQ_LEN> seq_b{};
    std::array<int64_t, SEQ_LEN + 1> h_prev{};
    std::array<int64_t, SEQ_LEN + 1> h_curr{};
    std::array<int64_t, SEQ_LEN + 1> e_row{};

    int64_t rng = 192837465;
    int64_t total_best = 0;
    int64_t ck = 0;

    for (int pair = 0; pair < N_PAIRS; ++pair) {
        for (int i = 0; i < SEQ_LEN; ++i) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t b = (rng >> 8) & 3;
            seq_a[static_cast<size_t>(i)] = b;
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            if ((rng % 5) == 0) {
                seq_b[static_cast<size_t>(i)] = (b + 1 + ((rng >> 4) % 3)) & 3;
            } else {
                seq_b[static_cast<size_t>(i)] = b;
            }
        }
        h_prev.fill(0);
        e_row.fill(-1000000);

        int64_t best_score = 0;
        int64_t best_end_i = 0;
        int64_t best_end_j = 0;
        for (int r = 1; r <= SEQ_LEN; ++r) {
            int64_t ai = seq_a[static_cast<size_t>(r - 1)];
            h_curr[0] = 0;
            int64_t f = -1000000;
            for (int c = 1; c <= SEQ_LEN; ++c) {
                auto uc = static_cast<size_t>(c);
                int64_t sub = (ai == seq_b[uc - 1]) ? MATCH_S : MISMATCH_S;
                int64_t e1 = h_prev[uc] + GAP_OPEN;
                int64_t e2 = e_row[uc] + GAP_EXT;
                int64_t ev = std::max(e1, e2);
                e_row[uc] = ev;

                int64_t f1 = h_curr[uc - 1] + GAP_OPEN;
                int64_t f2 = f + GAP_EXT;
                f = std::max(f1, f2);

                int64_t hv = std::max({int64_t{0}, h_prev[uc - 1] + sub, ev, f});
                h_curr[uc] = hv;
                if (hv > best_score) {
                    best_score = hv;
                    best_end_i = r;
                    best_end_j = c;
                }
            }
            h_prev = h_curr;
        }
        total_best += best_score;
        ck = (ck * 31 + best_score * 17 + best_end_i * 7 + best_end_j) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_best),
                static_cast<long long>(ck));
    return 0;
}
