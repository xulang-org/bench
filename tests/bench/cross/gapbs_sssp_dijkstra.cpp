#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int64_t inf_d = 1000000000000LL;
    constexpr int n = 8192;
    constexpr int m = 65536;

    std::vector<int> u_arr(static_cast<size_t>(m));
    std::vector<int> v_arr(static_cast<size_t>(m));
    std::vector<int64_t> w_arr(static_cast<size_t>(m));
    std::vector<int> deg(static_cast<size_t>(n), 0);

    uint64_t rng = 55667788ULL;
    for (int i = 0; i < m; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int u = static_cast<int>((rng >> 8) & 8191ULL);
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int v = static_cast<int>((rng >> 8) & 8191ULL);
        if (v == u) v = (v + 1) & 8191;
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        u_arr[static_cast<size_t>(i)] = u;
        v_arr[static_cast<size_t>(i)] = v;
        w_arr[static_cast<size_t>(i)] = 1 + static_cast<int64_t>((rng >> 8) & 255ULL);
        ++deg[static_cast<size_t>(u)];
    }

    std::vector<int> row_ptr(static_cast<size_t>(n + 1));
    std::vector<int> cur_pos(static_cast<size_t>(n));
    row_ptr[0] = 0;
    int acc_p = 0;
    for (int i = 0; i < n; ++i) {
        cur_pos[static_cast<size_t>(i)] = acc_p;
        acc_p += deg[static_cast<size_t>(i)];
        row_ptr[static_cast<size_t>(i + 1)] = acc_p;
    }

    std::vector<int> col_idx(static_cast<size_t>(m));
    std::vector<int64_t> col_w(static_cast<size_t>(m));
    for (int i = 0; i < m; ++i) {
        int u = u_arr[static_cast<size_t>(i)];
        int p = cur_pos[static_cast<size_t>(u)]++;
        col_idx[static_cast<size_t>(p)] = v_arr[static_cast<size_t>(i)];
        col_w[static_cast<size_t>(p)] = w_arr[static_cast<size_t>(i)];
    }

    std::vector<int64_t> dist(static_cast<size_t>(n));
    std::vector<int64_t> heap_d(static_cast<size_t>(m + n));
    std::vector<int> heap_v(static_cast<size_t>(m + n));

    int64_t total_settled = 0;
    int64_t ck = 0;

    for (int s_idx = 0; s_idx < 16; ++s_idx) {
        int src = (s_idx * 509 + 17) & 8191;
        std::fill(dist.begin(), dist.end(), inf_d);
        dist[static_cast<size_t>(src)] = 0;
        int hsize = 1;
        heap_d[0] = 0;
        heap_v[0] = src;

        while (hsize > 0) {
            int64_t d = heap_d[0];
            int u = heap_v[0];
            --hsize;
            if (hsize > 0) {
                heap_d[0] = heap_d[static_cast<size_t>(hsize)];
                heap_v[0] = heap_v[static_cast<size_t>(hsize)];
                int p = 0;
                for (;;) {
                    int lch = p * 2 + 1;
                    if (lch >= hsize) break;
                    int sm = lch;
                    int rch = lch + 1;
                    if (rch < hsize &&
                        (heap_d[static_cast<size_t>(rch)] < heap_d[static_cast<size_t>(lch)] ||
                         (heap_d[static_cast<size_t>(rch)] == heap_d[static_cast<size_t>(lch)] &&
                          heap_v[static_cast<size_t>(rch)] < heap_v[static_cast<size_t>(lch)]))) {
                        sm = rch;
                    }
                    if (heap_d[static_cast<size_t>(p)] < heap_d[static_cast<size_t>(sm)] ||
                        (heap_d[static_cast<size_t>(p)] == heap_d[static_cast<size_t>(sm)] &&
                         heap_v[static_cast<size_t>(p)] <= heap_v[static_cast<size_t>(sm)])) {
                        break;
                    }
                    std::swap(heap_d[static_cast<size_t>(p)], heap_d[static_cast<size_t>(sm)]);
                    std::swap(heap_v[static_cast<size_t>(p)], heap_v[static_cast<size_t>(sm)]);
                    p = sm;
                }
            }
            if (d == dist[static_cast<size_t>(u)]) {
                ++total_settled;
                int e_end = row_ptr[static_cast<size_t>(u + 1)];
                for (int e = row_ptr[static_cast<size_t>(u)]; e < e_end; ++e) {
                    int v = col_idx[static_cast<size_t>(e)];
                    int64_t nd = d + col_w[static_cast<size_t>(e)];
                    if (nd < dist[static_cast<size_t>(v)]) {
                        dist[static_cast<size_t>(v)] = nd;
                        int cp = hsize++;
                        heap_d[static_cast<size_t>(cp)] = nd;
                        heap_v[static_cast<size_t>(cp)] = v;
                        while (cp > 0) {
                            int par = (cp - 1) / 2;
                            if (heap_d[static_cast<size_t>(par)] < heap_d[static_cast<size_t>(cp)] ||
                                (heap_d[static_cast<size_t>(par)] == heap_d[static_cast<size_t>(cp)] &&
                                 heap_v[static_cast<size_t>(par)] <= heap_v[static_cast<size_t>(cp)])) {
                                break;
                            }
                            std::swap(heap_d[static_cast<size_t>(par)], heap_d[static_cast<size_t>(cp)]);
                            std::swap(heap_v[static_cast<size_t>(par)], heap_v[static_cast<size_t>(cp)]);
                            cp = par;
                        }
                    }
                }
            }
        }
        int64_t h = 0;
        for (int i = 0; i < n; ++i) {
            if (dist[static_cast<size_t>(i)] < inf_d) {
                h = (h * 131 + dist[static_cast<size_t>(i)]) % mod_v;
            }
        }
        ck = (ck * 31 + h) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_settled), static_cast<long long>(ck));
    return 0;
}
