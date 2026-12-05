#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int n = 8192, m = 98304, iters = 150;
    const double damp = 0.85;

    int *u_arr = (int *)malloc((size_t)m * sizeof(int));
    int *v_arr = (int *)malloc((size_t)m * sizeof(int));
    int *out_deg = (int *)calloc((size_t)n, sizeof(int));
    int *in_deg = (int *)calloc((size_t)n, sizeof(int));

    int64_t rng = 123456789LL;
    for (int i = 0; i < m; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int u;
        if ((rng & 3) == 0) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            u = (int)(rng & 255);
        } else {
            u = (int)((rng >> 8) & 8191);
        }
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int v = (int)((rng >> 8) & 8191);
        if (v == u) v = (v + 1) & 8191;
        u_arr[i] = u;
        v_arr[i] = v;
        out_deg[u]++;
        in_deg[v]++;
    }

    int *row_ptr = (int *)malloc((size_t)(n + 1) * sizeof(int));
    int *cur_pos = (int *)malloc((size_t)n * sizeof(int));
    row_ptr[0] = 0;
    int acc_p = 0;
    for (int i = 0; i < n; i++) {
        cur_pos[i] = acc_p;
        acc_p += in_deg[i];
        row_ptr[i + 1] = acc_p;
    }
    int *col_idx = (int *)malloc((size_t)m * sizeof(int));
    for (int i = 0; i < m; i++) {
        int v = v_arr[i];
        col_idx[cur_pos[v]++] = u_arr[i];
    }

    int *dangling = (int *)malloc((size_t)n * sizeof(int));
    int d_cnt = 0;
    for (int i = 0; i < n; i++) {
        if (out_deg[i] == 0) dangling[d_cnt++] = i;
    }

    double inv_n = 1.0 / (double)n;
    double base_score = (1.0 - damp) * inv_n;
    double *scores = (double *)malloc((size_t)n * sizeof(double));
    double *next_scores = (double *)malloc((size_t)n * sizeof(double));
    double *contrib = (double *)malloc((size_t)n * sizeof(double));
    for (int i = 0; i < n; i++) scores[i] = inv_n;

    double last_l1 = 0.0;
    for (int it = 0; it < iters; it++) {
        double dsum = 0.0;
        for (int i = 0; i < d_cnt; i++) dsum += scores[dangling[i]];
        double d_term = base_score + damp * dsum * inv_n;
        for (int i = 0; i < n; i++) {
            int od = out_deg[i];
            contrib[i] = (od > 0) ? (scores[i] / (double)od) : 0.0;
        }
        double l1 = 0.0;
        for (int v = 0; v < n; v++) {
            double sum = 0.0;
            int beg = row_ptr[v], end_p = row_ptr[v + 1];
            for (int e = beg; e < end_p; e++) sum += contrib[col_idx[e]];
            double ns = d_term + damp * sum;
            next_scores[v] = ns;
            l1 += fabs(ns - scores[v]);
        }
        for (int i = 0; i < n; i++) scores[i] = next_scores[i];
        last_l1 = l1;
    }

    int top_id = 0;
    double top_val = scores[0], top_sum = 0.0;
    for (int i = 0; i < n; i++) {
        if (scores[i] > top_val) { top_val = scores[i]; top_id = i; }
        if ((i & 31) == 0) top_sum += scores[i];
    }
    double scaled = last_l1 * 10000000.0 + top_sum * 10000000.0 + top_val * 10000000.0;
    free(u_arr); free(v_arr); free(out_deg); free(in_deg);
    free(row_ptr); free(cur_pos); free(col_idx); free(dangling);
    free(scores); free(next_scores); free(contrib);
    printf("%d\n%" PRId64 "\n", top_id, (int64_t)floor(scaled + 0.5));
    return 0;
}
