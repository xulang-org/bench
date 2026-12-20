#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007LL, inf_d = 1000000000000LL;
    const int n = 8192, m = 65536;

    int *u_arr = (int *)malloc((size_t)m * sizeof(int));
    int *v_arr = (int *)malloc((size_t)m * sizeof(int));
    int64_t *w_arr = (int64_t *)malloc((size_t)m * sizeof(int64_t));
    int *deg = (int *)calloc((size_t)n, sizeof(int));

    int64_t rng = 55667788LL;
    for (int i = 0; i < m; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int u = (int)((rng >> 8) & 8191);
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int v = (int)((rng >> 8) & 8191);
        if (v == u) v = (v + 1) & 8191;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        u_arr[i] = u; v_arr[i] = v; w_arr[i] = 1 + ((rng >> 8) & 255);
        deg[u]++;
    }

    int *row_ptr = (int *)malloc((size_t)(n + 1) * sizeof(int));
    int *cur_pos = (int *)malloc((size_t)n * sizeof(int));
    row_ptr[0] = 0;
    int acc_p = 0;
    for (int i = 0; i < n; i++) { cur_pos[i] = acc_p; acc_p += deg[i]; row_ptr[i + 1] = acc_p; }
    int *col_idx = (int *)malloc((size_t)m * sizeof(int));
    int64_t *col_w = (int64_t *)malloc((size_t)m * sizeof(int64_t));
    for (int i = 0; i < m; i++) {
        int u = u_arr[i], p = cur_pos[u]++;
        col_idx[p] = v_arr[i]; col_w[p] = w_arr[i];
    }

    int64_t *dist = (int64_t *)malloc((size_t)n * sizeof(int64_t));
    int64_t *heap_d = (int64_t *)malloc((size_t)(m + n) * sizeof(int64_t));
    int *heap_v = (int *)malloc((size_t)(m + n) * sizeof(int));

    int64_t total_settled = 0, ck = 0;
    for (int s_idx = 0; s_idx < 16; s_idx++) {
        int src = (s_idx * 509 + 17) & 8191;
        for (int i = 0; i < n; i++) dist[i] = inf_d;
        dist[src] = 0;
        int hsize = 1;
        heap_d[0] = 0; heap_v[0] = src;

        while (hsize > 0) {
            int64_t d = heap_d[0];
            int u = heap_v[0];
            hsize--;
            if (hsize > 0) {
                heap_d[0] = heap_d[hsize];
                heap_v[0] = heap_v[hsize];
                int p = 0;
                for (;;) {
                    int lch = p * 2 + 1;
                    if (lch >= hsize) break;
                    int sm = lch, rch = lch + 1;
                    if (rch < hsize && (heap_d[rch] < heap_d[lch] || (heap_d[rch] == heap_d[lch] && heap_v[rch] < heap_v[lch]))) sm = rch;
                    if (heap_d[p] < heap_d[sm] || (heap_d[p] == heap_d[sm] && heap_v[p] <= heap_v[sm])) break;
                    int64_t td = heap_d[p]; heap_d[p] = heap_d[sm]; heap_d[sm] = td;
                    int tv = heap_v[p]; heap_v[p] = heap_v[sm]; heap_v[sm] = tv;
                    p = sm;
                }
            }
            if (d == dist[u]) {
                total_settled++;
                for (int e = row_ptr[u]; e < row_ptr[u + 1]; e++) {
                    int v = col_idx[e];
                    int64_t nd = d + col_w[e];
                    if (nd < dist[v]) {
                        dist[v] = nd;
                        int cp = hsize++;
                        heap_d[cp] = nd; heap_v[cp] = v;
                        while (cp > 0) {
                            int par = (cp - 1) / 2;
                            if (heap_d[par] < heap_d[cp] || (heap_d[par] == heap_d[cp] && heap_v[par] <= heap_v[cp])) break;
                            int64_t td = heap_d[par]; heap_d[par] = heap_d[cp]; heap_d[cp] = td;
                            int tv = heap_v[par]; heap_v[par] = heap_v[cp]; heap_v[cp] = tv;
                            cp = par;
                        }
                    }
                }
            }
        }
        int64_t h = 0;
        for (int i = 0; i < n; i++) {
            if (dist[i] < inf_d) h = (h * 131 + dist[i]) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }

    free(u_arr); free(v_arr); free(w_arr); free(deg);
    free(row_ptr); free(cur_pos); free(col_idx); free(col_w);
    free(dist); free(heap_d); free(heap_v);
    printf("%" PRId64 "\n%" PRId64 "\n", total_settled, ck);
    return 0;
}
