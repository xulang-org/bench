#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct {
    int64_t *dir, *wrap, *grow, *shrink, *basis;
    int64_t *min_w, *max_w, *min_h, *max_h;
    int64_t *pad, *gap, *pref_w, *pref_h;
    int *first_ch, *next_sib;
    int64_t *meas_w, *meas_h, *out_x, *out_y, *out_w, *out_h;
} FlexTree;

static inline int64_t clamp_v(int64_t v, int64_t lo, int64_t hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

static void measure_pass(FlexTree *ft, int n, const int *post_order) {
    for (int pi = 0; pi < n; pi++) {
        int u = post_order[pi];
        int fc = ft->first_ch[u];
        if (fc == -1) {
            ft->meas_w[u] = clamp_v(ft->pref_w[u], ft->min_w[u], ft->max_w[u]);
            ft->meas_h[u] = clamp_v(ft->pref_h[u], ft->min_h[u], ft->max_h[u]);
        } else {
            int is_row = (ft->dir[u] == 0);
            int64_t g = ft->gap[u], p2 = ft->pad[u] * 2;
            int64_t main_sum = 0, cross_max = 0, cnt = 0;
            for (int ch = fc; ch != -1; ch = ft->next_sib[ch]) {
                int64_t cw = ft->meas_w[ch], ch_h = ft->meas_h[ch];
                if (is_row) {
                    main_sum += cw;
                    if (ch_h > cross_max) cross_max = ch_h;
                } else {
                    main_sum += ch_h;
                    if (cw > cross_max) cross_max = cw;
                }
                cnt++;
            }
            if (cnt > 1) main_sum += g * (cnt - 1);
            int64_t rw = is_row ? (main_sum + p2) : (cross_max + p2);
            int64_t rh = is_row ? (cross_max + p2) : (main_sum + p2);
            if (ft->pref_w[u] > 0) rw = ft->pref_w[u];
            if (ft->pref_h[u] > 0) rh = ft->pref_h[u];
            ft->meas_w[u] = clamp_v(rw, ft->min_w[u], ft->max_w[u]);
            ft->meas_h[u] = clamp_v(rh, ft->min_h[u], ft->max_h[u]);
        }
    }
}

static void layout_pass(FlexTree *ft, int n, const int *pre_order, int *ch_buf, int64_t *base_buf) {
    for (int pi = 0; pi < n; pi++) {
        int u = pre_order[pi];
        int fc = ft->first_ch[u];
        if (fc == -1) continue;
        int is_row = (ft->dir[u] == 0);
        int do_wrap = (ft->wrap[u] == 1);
        int64_t pad = ft->pad[u], g = ft->gap[u];
        int64_t inner_w = ft->out_w[u] - pad * 2;
        int64_t inner_h = ft->out_h[u] - pad * 2;
        if (inner_w < 0) inner_w = 0;
        if (inner_h < 0) inner_h = 0;
        int64_t avail_main = is_row ? inner_w : inner_h;
        int64_t avail_cross = is_row ? inner_h : inner_w;

        int cnt = 0;
        for (int ch = fc; ch != -1; ch = ft->next_sib[ch]) {
            ch_buf[cnt] = ch;
            int64_t b = ft->basis[ch];
            if (b < 0) b = is_row ? ft->meas_w[ch] : ft->meas_h[ch];
            base_buf[cnt++] = b;
        }
        int line_start = 0;
        int64_t cross_cursor = pad;
        while (line_start < cnt) {
            int line_end = line_start + 1;
            int64_t used_main = base_buf[line_start];
            if (do_wrap) {
                while (line_end < cnt) {
                    int64_t cand = used_main + g + base_buf[line_end];
                    if (cand > avail_main) break;
                    used_main = cand;
                    line_end++;
                }
            } else {
                while (line_end < cnt) {
                    used_main += g + base_buf[line_end];
                    line_end++;
                }
            }
            int64_t free_space = avail_main - used_main;
            int64_t sum_grow = 0, sum_shrink_w = 0;
            for (int k = line_start; k < line_end; k++) {
                int cid = ch_buf[k];
                sum_grow += ft->grow[cid];
                sum_shrink_w += ft->shrink[cid] * base_buf[k];
            }
            int64_t main_cursor = pad, line_cross = 0;
            for (int k = line_start; k < line_end; k++) {
                int cid = ch_buf[k];
                int64_t sz = base_buf[k];
                if (free_space > 0 && sum_grow > 0 && ft->grow[cid] > 0) {
                    sz += (free_space * ft->grow[cid]) / sum_grow;
                } else if (free_space < 0 && sum_shrink_w > 0 && ft->shrink[cid] > 0) {
                    sz += (free_space * ft->shrink[cid] * base_buf[k]) / sum_shrink_w;
                    if (sz < 0) sz = 0;
                }
                int64_t cw, ch_h;
                if (is_row) {
                    cw = clamp_v(sz, ft->min_w[cid], ft->max_w[cid]);
                    int64_t raw_h = (!do_wrap && ft->pref_h[cid] == 0) ? avail_cross : ft->meas_h[cid];
                    ch_h = clamp_v(raw_h, ft->min_h[cid], ft->max_h[cid]);
                    ft->out_x[cid] = ft->out_x[u] + main_cursor;
                    ft->out_y[cid] = ft->out_y[u] + cross_cursor;
                    main_cursor += cw + g;
                    if (ch_h > line_cross) line_cross = ch_h;
                } else {
                    ch_h = clamp_v(sz, ft->min_h[cid], ft->max_h[cid]);
                    int64_t raw_w = (!do_wrap && ft->pref_w[cid] == 0) ? avail_cross : ft->meas_w[cid];
                    cw = clamp_v(raw_w, ft->min_w[cid], ft->max_w[cid]);
                    ft->out_x[cid] = ft->out_x[u] + cross_cursor;
                    ft->out_y[cid] = ft->out_y[u] + main_cursor;
                    main_cursor += ch_h + g;
                    if (cw > line_cross) line_cross = cw;
                }
                ft->out_w[cid] = cw;
                ft->out_h[cid] = ch_h;
            }
            cross_cursor += line_cross + g;
            line_start = line_end;
        }
    }
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n = 1024, frames = 480;
    FlexTree ft;
    ft.dir = (int64_t *)calloc(n, sizeof(int64_t));
    ft.wrap = (int64_t *)calloc(n, sizeof(int64_t));
    ft.grow = (int64_t *)calloc(n, sizeof(int64_t));
    ft.shrink = (int64_t *)malloc(n * sizeof(int64_t));
    ft.basis = (int64_t *)malloc(n * sizeof(int64_t));
    ft.min_w = (int64_t *)calloc(n, sizeof(int64_t));
    ft.max_w = (int64_t *)malloc(n * sizeof(int64_t));
    ft.min_h = (int64_t *)calloc(n, sizeof(int64_t));
    ft.max_h = (int64_t *)malloc(n * sizeof(int64_t));
    ft.pad = (int64_t *)calloc(n, sizeof(int64_t));
    ft.gap = (int64_t *)calloc(n, sizeof(int64_t));
    ft.pref_w = (int64_t *)calloc(n, sizeof(int64_t));
    ft.pref_h = (int64_t *)calloc(n, sizeof(int64_t));
    ft.first_ch = (int *)malloc(n * sizeof(int));
    ft.next_sib = (int *)malloc(n * sizeof(int));
    ft.meas_w = (int64_t *)calloc(n, sizeof(int64_t));
    ft.meas_h = (int64_t *)calloc(n, sizeof(int64_t));
    ft.out_x = (int64_t *)calloc(n, sizeof(int64_t));
    ft.out_y = (int64_t *)calloc(n, sizeof(int64_t));
    ft.out_w = (int64_t *)calloc(n, sizeof(int64_t));
    ft.out_h = (int64_t *)calloc(n, sizeof(int64_t));
    int *last_ch = (int *)malloc(n * sizeof(int));
    for (int i = 0; i < n; i++) {
        ft.shrink[i] = 256; ft.basis[i] = -1; ft.max_w[i] = 1000000; ft.max_h[i] = 1000000;
        ft.first_ch[i] = -1; ft.next_sib[i] = -1; last_ch[i] = -1;
    }
    for (int i = 1; i < n; i++) {
        int p = (i - 1) / 5;
        if (ft.first_ch[p] == -1) ft.first_ch[p] = i; else ft.next_sib[last_ch[p]] = i;
        last_ch[p] = i;
    }
    int64_t rng = 55119933;
    for (int i = 0; i < n; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ft.dir[i] = rng & 1;
        if ((i % 7) == 0) ft.wrap[i] = 1;
        ft.grow[i] = ((rng >> 2) & 3) * 128;
        ft.shrink[i] = 128 + ((rng >> 4) & 3) * 64;
        if ((rng & 7) == 0) ft.basis[i] = (20 + ((rng >> 8) % 80)) * 256;
        ft.pad[i] = (2 + (i & 3) * 2) * 256;
        ft.gap[i] = (2 + ((i >> 2) & 3)) * 256;
        ft.min_w[i] = ft.min_h[i] = 8 * 256;
        ft.max_w[i] = ft.max_h[i] = 2000 * 256;
        if (ft.first_ch[i] == -1) {
            ft.pref_w[i] = (24 + ((rng >> 6) % 96)) * 256;
            ft.pref_h[i] = (16 + ((rng >> 10) % 48)) * 256;
        }
    }
    int *pre = (int *)malloc(n * sizeof(int)), *post = (int *)malloc(n * sizeof(int));
    int qh = 0, qt = 1; pre[0] = 0;
    while (qh < qt) {
        int u = pre[qh++];
        for (int ch = ft.first_ch[u]; ch != -1; ch = ft.next_sib[ch]) pre[qt++] = ch;
    }
    for (int i = 0; i < n; i++) post[i] = pre[n - 1 - i];

    int ch_buf[32]; int64_t base_buf[32];
    int64_t total_laid_out = 0, ck = 0;
    for (int fr = 0; fr < frames; fr++) {
        ft.out_x[0] = 0; ft.out_y[0] = 0;
        ft.out_w[0] = (int64_t)(800 + (fr % 60) * 12) * 256;
        ft.out_h[0] = (int64_t)(600 + (fr % 40) * 8) * 256;
        for (int k = 0; k < 32; k++) {
            int lid = 256 + ((fr * 29 + k * 23) % (n - 256));
            if (ft.first_ch[lid] == -1) ft.pref_w[lid] = (int64_t)(20 + ((fr + k * 7) % 100)) * 256;
        }
        measure_pass(&ft, n, post);
        layout_pass(&ft, n, pre, ch_buf, base_buf);
        total_laid_out += n;
        int64_t h = 0;
        for (int i = 0; i < n; i++) {
            h = (h * 33 + (ft.out_x[i] >> 8) + (ft.out_y[i] >> 8) * 3 + (ft.out_w[i] >> 8) * 7 + (ft.out_h[i] >> 8) * 11) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_laid_out, ck);
    free(ft.dir); free(ft.wrap); free(ft.grow); free(ft.shrink); free(ft.basis);
    free(ft.min_w); free(ft.max_w); free(ft.min_h); free(ft.max_h);
    free(ft.pad); free(ft.gap); free(ft.pref_w); free(ft.pref_h);
    free(ft.first_ch); free(ft.next_sib);
    free(ft.meas_w); free(ft.meas_h); free(ft.out_x); free(ft.out_y); free(ft.out_w); free(ft.out_h);
    free(last_ch); free(pre); free(post);
    return 0;
}
