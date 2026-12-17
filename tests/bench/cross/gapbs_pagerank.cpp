#include <cmath>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

int main() {
    constexpr int n = 8192;
    constexpr int m = 98304;
    constexpr int iters = 150;
    constexpr double damp = 0.85;

    std::vector<int> u_arr(static_cast<size_t>(m));
    std::vector<int> v_arr(static_cast<size_t>(m));
    std::vector<int> out_deg(static_cast<size_t>(n), 0);
    std::vector<int> in_deg(static_cast<size_t>(n), 0);

    uint64_t rng = 123456789ULL;
    for (int i = 0; i < m; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int u = 0;
        if ((rng & 3ULL) == 0) {
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            u = static_cast<int>(rng & 255ULL);
        } else {
            u = static_cast<int>((rng >> 8) & 8191ULL);
        }
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int v = static_cast<int>((rng >> 8) & 8191ULL);
        if (v == u) v = (v + 1) & 8191;
        u_arr[static_cast<size_t>(i)] = u;
        v_arr[static_cast<size_t>(i)] = v;
        ++out_deg[static_cast<size_t>(u)];
        ++in_deg[static_cast<size_t>(v)];
    }

    std::vector<int> row_ptr(static_cast<size_t>(n + 1));
    std::vector<int> cur_pos(static_cast<size_t>(n));
    row_ptr[0] = 0;
    int acc_p = 0;
    for (int i = 0; i < n; ++i) {
        cur_pos[static_cast<size_t>(i)] = acc_p;
        acc_p += in_deg[static_cast<size_t>(i)];
        row_ptr[static_cast<size_t>(i + 1)] = acc_p;
    }
    std::vector<int> col_idx(static_cast<size_t>(m));
    for (int i = 0; i < m; ++i) {
        int v = v_arr[static_cast<size_t>(i)];
        col_idx[static_cast<size_t>(cur_pos[static_cast<size_t>(v)]++)] = u_arr[static_cast<size_t>(i)];
    }

    std::vector<int> dangling;
    dangling.reserve(static_cast<size_t>(n));
    for (int i = 0; i < n; ++i) {
        if (out_deg[static_cast<size_t>(i)] == 0) dangling.push_back(i);
    }

    double inv_n = 1.0 / static_cast<double>(n);
    double base_score = (1.0 - damp) * inv_n;
    std::vector<double> scores(static_cast<size_t>(n), inv_n);
    std::vector<double> next_scores(static_cast<size_t>(n));
    std::vector<double> contrib(static_cast<size_t>(n));

    double last_l1 = 0.0;
    for (int it = 0; it < iters; ++it) {
        double dsum = 0.0;
        for (int idx : dangling) {
            dsum += scores[static_cast<size_t>(idx)];
        }
        double d_term = base_score + damp * dsum * inv_n;
        for (int i = 0; i < n; ++i) {
            int od = out_deg[static_cast<size_t>(i)];
            contrib[static_cast<size_t>(i)] = (od > 0) ? (scores[static_cast<size_t>(i)] / static_cast<double>(od)) : 0.0;
        }
        double l1 = 0.0;
        for (int v = 0; v < n; ++v) {
            double sum = 0.0;
            int beg = row_ptr[static_cast<size_t>(v)];
            int end_p = row_ptr[static_cast<size_t>(v + 1)];
            for (int e = beg; e < end_p; ++e) {
                sum += contrib[static_cast<size_t>(col_idx[static_cast<size_t>(e)])];
            }
            double ns = d_term + damp * sum;
            next_scores[static_cast<size_t>(v)] = ns;
            l1 += std::fabs(ns - scores[static_cast<size_t>(v)]);
        }
        std::swap(scores, next_scores);
        last_l1 = l1;
    }

    int top_id = 0;
    double top_val = scores[0];
    double top_sum = 0.0;
    for (int i = 0; i < n; ++i) {
        double s = scores[static_cast<size_t>(i)];
        if (s > top_val) {
            top_val = s;
            top_id = i;
        }
        if ((i & 31) == 0) top_sum += s;
    }
    double scaled = last_l1 * 10000000.0 + top_sum * 10000000.0 + top_val * 10000000.0;

    std::printf("%d\n%lld\n", top_id, static_cast<long long>(static_cast<int64_t>(std::floor(scaled + 0.5))));
    return 0;
}
