#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int n = 4096;
    constexpr int raw_m = 65536;

    std::vector<int> raw_u(static_cast<size_t>(raw_m));
    std::vector<int> raw_v(static_cast<size_t>(raw_m));
    std::vector<int> raw_deg(static_cast<size_t>(n), 0);

    uint64_t rng = 77112233ULL;
    for (int i = 0; i < raw_m; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int u = 0;
        int v = 0;
        if ((rng & 3ULL) != 0) {
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            int base = static_cast<int>(((rng >> 12) & 7ULL) * 512ULL);
            u = base + static_cast<int>(rng & 255ULL);
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            v = base + static_cast<int>(rng & 255ULL);
        } else {
            u = static_cast<int>((rng >> 8) & 4095ULL);
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            v = static_cast<int>((rng >> 8) & 4095ULL);
        }
        if (u == v) v = (v + 1) & 4095;
        if (u > v) std::swap(u, v);
        raw_u[static_cast<size_t>(i)] = u;
        raw_v[static_cast<size_t>(i)] = v;
        ++raw_deg[static_cast<size_t>(u)];
        ++raw_deg[static_cast<size_t>(v)];
    }

    std::vector<int> u_ptr(static_cast<size_t>(n + 1));
    std::vector<int> u_cur(static_cast<size_t>(n));
    u_ptr[0] = 0;
    int acc = 0;
    for (int i = 0; i < n; ++i) {
        u_cur[static_cast<size_t>(i)] = acc;
        acc += raw_deg[static_cast<size_t>(i)];
        u_ptr[static_cast<size_t>(i + 1)] = acc;
    }

    std::vector<int> u_adj(static_cast<size_t>(acc));
    for (int i = 0; i < raw_m; ++i) {
        int u = raw_u[static_cast<size_t>(i)];
        int v = raw_v[static_cast<size_t>(i)];
        u_adj[static_cast<size_t>(u_cur[static_cast<size_t>(u)]++)] = v;
        u_adj[static_cast<size_t>(u_cur[static_cast<size_t>(v)]++)] = u;
    }

    std::vector<int> true_deg(static_cast<size_t>(n));
    std::vector<int> dedup_end(static_cast<size_t>(n));
    for (int i = 0; i < n; ++i) {
        int beg = u_ptr[static_cast<size_t>(i)];
        int end_p = u_ptr[static_cast<size_t>(i + 1)];
        std::sort(u_adj.begin() + beg, u_adj.begin() + end_p);
        int w = beg;
        int prev = -1;
        for (int r = beg; r < end_p; ++r) {
            int val = u_adj[static_cast<size_t>(r)];
            if (val != prev) {
                u_adj[static_cast<size_t>(w++)] = val;
                prev = val;
            }
        }
        dedup_end[static_cast<size_t>(i)] = w;
        true_deg[static_cast<size_t>(i)] = w - beg;
    }

    std::vector<int> dir_deg(static_cast<size_t>(n), 0);
    for (int u = 0; u < n; ++u) {
        int du = true_deg[static_cast<size_t>(u)];
        for (int r = u_ptr[static_cast<size_t>(u)]; r < dedup_end[static_cast<size_t>(u)]; ++r) {
            int v = u_adj[static_cast<size_t>(r)];
            int dv = true_deg[static_cast<size_t>(v)];
            if (du < dv || (du == dv && u < v)) ++dir_deg[static_cast<size_t>(u)];
        }
    }

    std::vector<int> row_ptr(static_cast<size_t>(n + 1));
    row_ptr[0] = 0;
    int dir_m = 0;
    for (int i = 0; i < n; ++i) {
        dir_m += dir_deg[static_cast<size_t>(i)];
        row_ptr[static_cast<size_t>(i + 1)] = dir_m;
    }

    std::vector<int> col_idx(static_cast<size_t>(dir_m));
    for (int u = 0; u < n; ++u) {
        int du = true_deg[static_cast<size_t>(u)];
        int w = row_ptr[static_cast<size_t>(u)];
        for (int r = u_ptr[static_cast<size_t>(u)]; r < dedup_end[static_cast<size_t>(u)]; ++r) {
            int v = u_adj[static_cast<size_t>(r)];
            int dv = true_deg[static_cast<size_t>(v)];
            if (du < dv || (du == dv && u < v)) col_idx[static_cast<size_t>(w++)] = v;
        }
        std::sort(col_idx.begin() + row_ptr[static_cast<size_t>(u)], col_idx.begin() + w);
    }

    int64_t total_tris = 0;
    int64_t ck = 0;
    for (int64_t pass = 0; pass < 24; ++pass) {
        int64_t tris = 0;
        int64_t h = 0;
        for (int u = 0; u < n; ++u) {
            int u_beg = row_ptr[static_cast<size_t>(u)];
            int u_end = row_ptr[static_cast<size_t>(u + 1)];
            for (int ei = u_beg; ei < u_end; ++ei) {
                int v = col_idx[static_cast<size_t>(ei)];
                int p1 = u_beg;
                int p2 = row_ptr[static_cast<size_t>(v)];
                int v_end = row_ptr[static_cast<size_t>(v + 1)];
                while (p1 < u_end && p2 < v_end) {
                    int a = col_idx[static_cast<size_t>(p1)];
                    int b = col_idx[static_cast<size_t>(p2)];
                    if (a == b) {
                        ++tris;
                        h = (h * 33 + a + u + pass) % mod_v;
                        ++p1;
                        ++p2;
                    } else if (a < b) {
                        ++p1;
                    } else {
                        ++p2;
                    }
                }
            }
        }
        total_tris += tris;
        ck = (ck * 31 + h) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_tris), static_cast<long long>(ck));
    return 0;
}
