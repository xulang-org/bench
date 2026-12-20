#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static void sort_slice(int *arr, int lo, int hi) {
    for (int i = lo + 1; i < hi; i++) {
        int key = arr[i], j = i - 1;
        while (j >= lo && arr[j] > key) {
            arr[j + 1] = arr[j];
            j--;
        }
        arr[j + 1] = key;
    }
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int n = 4096, raw_m = 65536;
    int *raw_u = (int *)malloc((size_t)raw_m * sizeof(int));
    int *raw_v = (int *)malloc((size_t)raw_m * sizeof(int));
    int *raw_deg = (int *)calloc((size_t)n, sizeof(int));

    int64_t rng = 77112233LL;
    for (int i = 0; i < raw_m; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int u, v;
        if ((rng & 3) != 0) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int base = (int)(((rng >> 12) & 7) * 512);
            u = base + (int)(rng & 255);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            v = base + (int)(rng & 255);
        } else {
            u = (int)((rng >> 8) & 4095);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            v = (int)((rng >> 8) & 4095);
        }
        if (u == v) v = (v + 1) & 4095;
        if (u > v) { int t = u; u = v; v = t; }
        raw_u[i] = u; raw_v[i] = v;
        raw_deg[u]++; raw_deg[v]++;
    }

    int *u_ptr = (int *)malloc((size_t)(n + 1) * sizeof(int));
    int *u_cur = (int *)malloc((size_t)n * sizeof(int));
    u_ptr[0] = 0;
    int acc = 0;
    for (int i = 0; i < n; i++) { u_cur[i] = acc; acc += raw_deg[i]; u_ptr[i + 1] = acc; }
    int *u_adj = (int *)malloc((size_t)acc * sizeof(int));
    for (int i = 0; i < raw_m; i++) {
        int u = raw_u[i], v = raw_v[i];
        u_adj[u_cur[u]++] = v;
        u_adj[u_cur[v]++] = u;
    }

    int *true_deg = (int *)malloc((size_t)n * sizeof(int));
    int *dedup_end = (int *)malloc((size_t)n * sizeof(int));
    for (int i = 0; i < n; i++) {
        int beg = u_ptr[i], end_p = u_ptr[i + 1];
        sort_slice(u_adj, beg, end_p);
        int w = beg, prev = -1;
        for (int r = beg; r < end_p; r++) {
            int val = u_adj[r];
            if (val != prev) { u_adj[w++] = val; prev = val; }
        }
        dedup_end[i] = w;
        true_deg[i] = w - beg;
    }

    int *dir_deg = (int *)calloc((size_t)n, sizeof(int));
    for (int u = 0; u < n; u++) {
        int du = true_deg[u];
        for (int r = u_ptr[u]; r < dedup_end[u]; r++) {
            int v = u_adj[r], dv = true_deg[v];
            if (du < dv || (du == dv && u < v)) dir_deg[u]++;
        }
    }

    int *row_ptr = (int *)malloc((size_t)(n + 1) * sizeof(int));
    row_ptr[0] = 0;
    int dir_m = 0;
    for (int i = 0; i < n; i++) { dir_m += dir_deg[i]; row_ptr[i + 1] = dir_m; }
    int *col_idx = (int *)malloc((size_t)dir_m * sizeof(int));
    for (int u = 0; u < n; u++) {
        int du = true_deg[u], w = row_ptr[u];
        for (int r = u_ptr[u]; r < dedup_end[u]; r++) {
            int v = u_adj[r], dv = true_deg[v];
            if (du < dv || (du == dv && u < v)) col_idx[w++] = v;
        }
        sort_slice(col_idx, row_ptr[u], w);
    }

    int64_t total_tris = 0, ck = 0;
    for (int64_t pass = 0; pass < 24; pass++) {
        int64_t tris = 0, h = 0;
        for (int u = 0; u < n; u++) {
            int u_beg = row_ptr[u], u_end = row_ptr[u + 1];
            for (int ei = u_beg; ei < u_end; ei++) {
                int v = col_idx[ei];
                int p1 = u_beg, p2 = row_ptr[v], v_end = row_ptr[v + 1];
                while (p1 < u_end && p2 < v_end) {
                    int a = col_idx[p1], b = col_idx[p2];
                    if (a == b) {
                        tris++;
                        h = (h * 33 + a + u + pass) % mod_v;
                        p1++; p2++;
                    } else if (a < b) p1++;
                    else p2++;
                }
            }
        }
        total_tris += tris;
        ck = (ck * 31 + h) % mod_v;
    }

    free(raw_u); free(raw_v); free(raw_deg); free(u_ptr); free(u_cur); free(u_adj);
    free(true_deg); free(dedup_end); free(dir_deg); free(row_ptr); free(col_idx);
    printf("%" PRId64 "\n%" PRId64 "\n", total_tris, ck);
    return 0;
}
