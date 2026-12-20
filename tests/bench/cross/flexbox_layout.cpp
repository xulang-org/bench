#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int N = 1024;
constexpr int FRAMES = 480;

inline int64_t clamp_v(int64_t v, int64_t lo, int64_t hi) {
    return std::clamp(v, lo, hi);
}

struct FlexTree {
    std::vector<int64_t> dir, wrap, grow, shrink, basis;
    std::vector<int64_t> min_w, max_w, min_h, max_h;
    std::vector<int64_t> pad, gap, pref_w, pref_h;
    std::vector<int> first_ch, next_sib;
    std::vector<int64_t> meas_w, meas_h, out_x, out_y, out_w, out_h;

    explicit FlexTree(int n)
        : dir(static_cast<size_t>(n), 0),
          wrap(static_cast<size_t>(n), 0),
          grow(static_cast<size_t>(n), 0),
          shrink(static_cast<size_t>(n), 256),
          basis(static_cast<size_t>(n), -1),
          min_w(static_cast<size_t>(n), 0),
          max_w(static_cast<size_t>(n), 1000000),
          min_h(static_cast<size_t>(n), 0),
          max_h(static_cast<size_t>(n), 1000000),
          pad(static_cast<size_t>(n), 0),
          gap(static_cast<size_t>(n), 0),
          pref_w(static_cast<size_t>(n), 0),
          pref_h(static_cast<size_t>(n), 0),
          first_ch(static_cast<size_t>(n), -1),
          next_sib(static_cast<size_t>(n), -1),
          meas_w(static_cast<size_t>(n), 0),
          meas_h(static_cast<size_t>(n), 0),
          out_x(static_cast<size_t>(n), 0),
          out_y(static_cast<size_t>(n), 0),
          out_w(static_cast<size_t>(n), 0),
          out_h(static_cast<size_t>(n), 0) {}

    void measure_pass(const std::vector<int>& post_order) {
        for (int u : post_order) {
            auto uu = static_cast<size_t>(u);
            int fc = first_ch[uu];
            if (fc == -1) {
                meas_w[uu] = clamp_v(pref_w[uu], min_w[uu], max_w[uu]);
                meas_h[uu] = clamp_v(pref_h[uu], min_h[uu], max_h[uu]);
            } else {
                bool is_row = (dir[uu] == 0);
                int64_t g = gap[uu];
                int64_t p2 = pad[uu] * 2;
                int64_t main_sum = 0;
                int64_t cross_max = 0;
                int64_t cnt = 0;
                for (int ch = fc; ch != -1; ch = next_sib[static_cast<size_t>(ch)]) {
                    auto uch = static_cast<size_t>(ch);
                    int64_t cw = meas_w[uch];
                    int64_t ch_h = meas_h[uch];
                    if (is_row) {
                        main_sum += cw;
                        if (ch_h > cross_max) cross_max = ch_h;
                    } else {
                        main_sum += ch_h;
                        if (cw > cross_max) cross_max = cw;
                    }
                    ++cnt;
                }
                if (cnt > 1) main_sum += g * (cnt - 1);
                int64_t rw = is_row ? (main_sum + p2) : (cross_max + p2);
                int64_t rh = is_row ? (cross_max + p2) : (main_sum + p2);
                if (pref_w[uu] > 0) rw = pref_w[uu];
                if (pref_h[uu] > 0) rh = pref_h[uu];
                meas_w[uu] = clamp_v(rw, min_w[uu], max_w[uu]);
                meas_h[uu] = clamp_v(rh, min_h[uu], max_h[uu]);
            }
        }
    }

    void layout_pass(const std::vector<int>& pre_order,
                     std::array<int, 32>& ch_buf,
                     std::array<int64_t, 32>& base_buf) {
        for (int u : pre_order) {
            auto uu = static_cast<size_t>(u);
            int fc = first_ch[uu];
            if (fc == -1) continue;
            bool is_row = (dir[uu] == 0);
            bool do_wrap = (wrap[uu] == 1);
            int64_t p = pad[uu];
            int64_t g = gap[uu];
            int64_t inner_w = std::max<int64_t>(0, out_w[uu] - p * 2);
            int64_t inner_h = std::max<int64_t>(0, out_h[uu] - p * 2);
            int64_t avail_main = is_row ? inner_w : inner_h;
            int64_t avail_cross = is_row ? inner_h : inner_w;

            int cnt = 0;
            for (int ch = fc; ch != -1; ch = next_sib[static_cast<size_t>(ch)]) {
                auto uch = static_cast<size_t>(ch);
                ch_buf[static_cast<size_t>(cnt)] = ch;
                int64_t b = basis[uch];
                if (b < 0) b = is_row ? meas_w[uch] : meas_h[uch];
                base_buf[static_cast<size_t>(cnt++)] = b;
            }
            int line_start = 0;
            int64_t cross_cursor = p;
            while (line_start < cnt) {
                int line_end = line_start + 1;
                int64_t used_main = base_buf[static_cast<size_t>(line_start)];
                if (do_wrap) {
                    while (line_end < cnt) {
                        int64_t cand = used_main + g + base_buf[static_cast<size_t>(line_end)];
                        if (cand > avail_main) break;
                        used_main = cand;
                        ++line_end;
                    }
                } else {
                    while (line_end < cnt) {
                        used_main += g + base_buf[static_cast<size_t>(line_end)];
                        ++line_end;
                    }
                }
                int64_t free_space = avail_main - used_main;
                int64_t sum_grow = 0;
                int64_t sum_shrink_w = 0;
                for (int k = line_start; k < line_end; ++k) {
                    auto uk = static_cast<size_t>(k);
                    auto cid = static_cast<size_t>(ch_buf[uk]);
                    sum_grow += grow[cid];
                    sum_shrink_w += shrink[cid] * base_buf[uk];
                }
                int64_t main_cursor = p;
                int64_t line_cross = 0;
                for (int k = line_start; k < line_end; ++k) {
                    auto uk = static_cast<size_t>(k);
                    auto cid = static_cast<size_t>(ch_buf[uk]);
                    int64_t sz = base_buf[uk];
                    if (free_space > 0 && sum_grow > 0 && grow[cid] > 0) {
                        sz += (free_space * grow[cid]) / sum_grow;
                    } else if (free_space < 0 && sum_shrink_w > 0 && shrink[cid] > 0) {
                        sz += (free_space * shrink[cid] * base_buf[uk]) / sum_shrink_w;
                        if (sz < 0) sz = 0;
                    }
                    int64_t cw, ch_h;
                    if (is_row) {
                        cw = clamp_v(sz, min_w[cid], max_w[cid]);
                        int64_t raw_h = (!do_wrap && pref_h[cid] == 0) ? avail_cross : meas_h[cid];
                        ch_h = clamp_v(raw_h, min_h[cid], max_h[cid]);
                        out_x[cid] = out_x[uu] + main_cursor;
                        out_y[cid] = out_y[uu] + cross_cursor;
                        main_cursor += cw + g;
                        if (ch_h > line_cross) line_cross = ch_h;
                    } else {
                        ch_h = clamp_v(sz, min_h[cid], max_h[cid]);
                        int64_t raw_w = (!do_wrap && pref_w[cid] == 0) ? avail_cross : meas_w[cid];
                        cw = clamp_v(raw_w, min_w[cid], max_w[cid]);
                        out_x[cid] = out_x[uu] + cross_cursor;
                        out_y[cid] = out_y[uu] + main_cursor;
                        main_cursor += ch_h + g;
                        if (cw > line_cross) line_cross = cw;
                    }
                    out_w[cid] = cw;
                    out_h[cid] = ch_h;
                }
                cross_cursor += line_cross + g;
                line_start = line_end;
            }
        }
    }
};

}  // namespace

int main() {
    FlexTree ft(N);
    std::vector<int> last_ch(N, -1);
    for (int i = 1; i < N; ++i) {
        auto p = static_cast<size_t>((i - 1) / 5);
        if (ft.first_ch[p] == -1) {
            ft.first_ch[p] = i;
        } else {
            ft.next_sib[static_cast<size_t>(last_ch[p])] = i;
        }
        last_ch[p] = i;
    }

    int64_t rng = 55119933;
    for (int i = 0; i < N; ++i) {
        auto ui = static_cast<size_t>(i);
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        ft.dir[ui] = rng & 1;
        if ((i % 7) == 0) ft.wrap[ui] = 1;
        ft.grow[ui] = ((rng >> 2) & 3) * 128;
        ft.shrink[ui] = 128 + ((rng >> 4) & 3) * 64;
        if ((rng & 7) == 0) ft.basis[ui] = (20 + ((rng >> 8) % 80)) * 256;
        ft.pad[ui] = (2 + (i & 3) * 2) * 256;
        ft.gap[ui] = (2 + ((i >> 2) & 3)) * 256;
        ft.min_w[ui] = ft.min_h[ui] = 8 * 256;
        ft.max_w[ui] = ft.max_h[ui] = 2000 * 256;
        if (ft.first_ch[ui] == -1) {
            ft.pref_w[ui] = (24 + ((rng >> 6) % 96)) * 256;
            ft.pref_h[ui] = (16 + ((rng >> 10) % 48)) * 256;
        }
    }

    std::vector<int> pre(N);
    std::vector<int> post(N);
    int qh = 0;
    int qt = 1;
    pre[0] = 0;
    while (qh < qt) {
        int u = pre[static_cast<size_t>(qh++)];
        for (int ch = ft.first_ch[static_cast<size_t>(u)]; ch != -1;
             ch = ft.next_sib[static_cast<size_t>(ch)]) {
            pre[static_cast<size_t>(qt++)] = ch;
        }
    }
    for (int i = 0; i < N; ++i) {
        post[static_cast<size_t>(i)] = pre[static_cast<size_t>(N - 1 - i)];
    }

    std::array<int, 32> ch_buf{};
    std::array<int64_t, 32> base_buf{};
    int64_t total_laid_out = 0;
    int64_t ck = 0;
    for (int fr = 0; fr < FRAMES; ++fr) {
        ft.out_x[0] = 0;
        ft.out_y[0] = 0;
        ft.out_w[0] = static_cast<int64_t>(800 + (fr % 60) * 12) * 256;
        ft.out_h[0] = static_cast<int64_t>(600 + (fr % 40) * 8) * 256;
        for (int k = 0; k < 32; ++k) {
            auto lid = static_cast<size_t>(256 + ((fr * 29 + k * 23) % (N - 256)));
            if (ft.first_ch[lid] == -1) {
                ft.pref_w[lid] = static_cast<int64_t>(20 + ((fr + k * 7) % 100)) * 256;
            }
        }
        ft.measure_pass(post);
        ft.layout_pass(pre, ch_buf, base_buf);
        total_laid_out += N;
        int64_t h = 0;
        for (size_t i = 0; i < N; ++i) {
            h = (h * 33 + (ft.out_x[i] >> 8) + (ft.out_y[i] >> 8) * 3 +
                 (ft.out_w[i] >> 8) * 7 + (ft.out_h[i] >> 8) * 11) % MOD_V;
        }
        ck = (ck * 31 + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_laid_out),
                static_cast<long long>(ck));
    return 0;
}
