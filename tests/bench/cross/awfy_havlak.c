#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_N 2048
#define MAX_E 8192

typedef struct {
    int out_head[MAX_N], out_to[MAX_E], out_next[MAX_E], out_cnt;
    int in_head[MAX_N], in_from[MAX_E], in_next[MAX_E], in_cnt;
    int n_nodes;
} HavlakCFG;

static void add_edge(HavlakCFG *cfg, int u, int v) {
    int oe = cfg->out_cnt++;
    cfg->out_to[oe] = v; cfg->out_next[oe] = cfg->out_head[u]; cfg->out_head[u] = oe;
    int ie = cfg->in_cnt++;
    cfg->in_from[ie] = u; cfg->in_next[ie] = cfg->in_head[v]; cfg->in_head[v] = ie;
    if (u + 1 > cfg->n_nodes) cfg->n_nodes = u + 1;
    if (v + 1 > cfg->n_nodes) cfg->n_nodes = v + 1;
}
static int build_diamond(HavlakCFG *cfg, int s) {
    add_edge(cfg, s, s + 1); add_edge(cfg, s, s + 2);
    add_edge(cfg, s + 1, s + 3); add_edge(cfg, s + 2, s + 3);
    return s + 3;
}
static int build_straight(HavlakCFG *cfg, int s, int n) {
    for (int i = 0; i < n; i++) add_edge(cfg, s + i, s + i + 1);
    return s + n;
}
static int build_base_loop(HavlakCFG *cfg, int from_n) {
    int header = build_straight(cfg, from_n, 1);
    int d1 = build_diamond(cfg, header);
    int d11 = build_straight(cfg, d1, 1);
    int d2 = build_diamond(cfg, d11);
    int footer = build_straight(cfg, d2, 1);
    add_edge(cfg, d2, d11); add_edge(cfg, d1, header); add_edge(cfg, footer, from_n);
    return build_straight(cfg, footer, 1);
}
static int uf_find(int *uf, int x) {
    int r = x;
    while (uf[r] != r) r = uf[r];
    int c = x;
    while (c != r) { int nx = uf[c]; uf[c] = r; c = nx; }
    return r;
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    HavlakCFG *cfg = (HavlakCFG *)malloc(sizeof(HavlakCFG));
    cfg->out_cnt = cfg->in_cnt = cfg->n_nodes = 0;
    for (int i = 0; i < MAX_N; i++) cfg->out_head[i] = cfg->in_head[i] = -1;
    for (int i = 0; i < MAX_E; i++) cfg->out_next[i] = cfg->in_next[i] = -1;

    add_edge(cfg, 0, 2);
    for (int par = 0; par < 8; par++) {
        int cur = 2;
        for (int i = 0; i < 6; i++) cur = build_base_loop(cfg, cur);
        int ns = cfg->n_nodes;
        add_edge(cfg, cur, ns);
        int d = build_diamond(cfg, ns);
        add_edge(cfg, d, 3);
    }
    add_edge(cfg, cfg->n_nodes - 1, 1);

    int n = cfg->n_nodes;
    int *number = (int *)malloc((size_t)n * sizeof(int));
    int *nodes_by_dfs = (int *)malloc((size_t)n * sizeof(int));
    int *last_dfs = (int *)malloc((size_t)n * sizeof(int));
    int *header = (int *)malloc((size_t)n * sizeof(int));
    int *node_type = (int *)malloc((size_t)n * sizeof(int));
    int *uf = (int *)malloc((size_t)n * sizeof(int));
    int *dfs_stk_node = (int *)malloc((size_t)n * sizeof(int));
    int *dfs_stk_edge = (int *)malloc((size_t)n * sizeof(int));
    int *work = (int *)malloc((size_t)n * sizeof(int));
    int *pool_mark = (int *)malloc((size_t)n * sizeof(int));
    int *bp_head = (int *)malloc((size_t)n * sizeof(int));
    int *nbp_head = (int *)malloc((size_t)n * sizeof(int));
    int *bp_val = (int *)malloc(MAX_E * sizeof(int));
    int *bp_next = (int *)malloc(MAX_E * sizeof(int));
    int *nbp_val = (int *)malloc(MAX_E * sizeof(int));
    int *nbp_next = (int *)malloc(MAX_E * sizeof(int));

    int64_t total_loops = 0, ck = 0;
    for (int rep = 0; rep < 500; rep++) {
        for (int i = 0; i < n; i++) {
            number[i] = -1; last_dfs[i] = -1; header[i] = 0; node_type[i] = 1; uf[i] = i;
            bp_head[i] = -1; nbp_head[i] = -1; pool_mark[i] = 0;
        }
        node_type[0] = 0; number[0] = 0; nodes_by_dfs[0] = 0;
        int dfs_cnt = 1, sp = 1;
        dfs_stk_node[0] = 0; dfs_stk_edge[0] = cfg->out_head[0];
        while (sp > 0) {
            int u = dfs_stk_node[sp - 1], e = dfs_stk_edge[sp - 1];
            if (e != -1) {
                dfs_stk_edge[sp - 1] = cfg->out_next[e];
                int v = cfg->out_to[e];
                if (number[v] == -1) {
                    number[v] = dfs_cnt; nodes_by_dfs[dfs_cnt++] = v;
                    dfs_stk_node[sp] = v; dfs_stk_edge[sp] = cfg->out_head[v]; sp++;
                }
            } else {
                last_dfs[u] = dfs_cnt - 1; sp--;
            }
        }

        int bp_cnt = 0, nbp_cnt = 0;
        for (int w_dfs = 0; w_dfs < dfs_cnt; w_dfs++) {
            int w = nodes_by_dfs[w_dfs], ie = cfg->in_head[w];
            while (ie != -1) {
                int v = cfg->in_from[ie];
                if (number[v] != -1) {
                    int vn = number[v];
                    if (w_dfs <= vn && vn <= last_dfs[w]) {
                        bp_val[bp_cnt] = vn; bp_next[bp_cnt] = bp_head[w_dfs]; bp_head[w_dfs] = bp_cnt++;
                    } else {
                        nbp_val[nbp_cnt] = vn; nbp_next[nbp_cnt] = nbp_head[w_dfs]; nbp_head[w_dfs] = nbp_cnt++;
                    }
                }
                ie = cfg->in_next[ie];
            }
        }

        int64_t loops_found = 0;
        int mark_gen = 0;
        for (int w_dfs = dfs_cnt - 1; w_dfs >= 0; w_dfs--) {
            int node_pool_cnt = 0, be = bp_head[w_dfs];
            while (be != -1) {
                int v_dfs = bp_val[be];
                if (v_dfs != w_dfs) { mark_gen++; work[node_pool_cnt++] = uf_find(uf, v_dfs); }
                else node_type[w_dfs] = 3;
                be = bp_next[be];
            }
            if (node_pool_cnt > 0) {
                mark_gen++;
                int wl_len = 0;
                for (int pi = 0; pi < node_pool_cnt; pi++) {
                    int nd = work[pi];
                    if (pool_mark[nd] != mark_gen) { pool_mark[nd] = mark_gen; work[wl_len++] = nd; }
                }
                node_type[w_dfs] = 2;
                for (int wi = 0; wi < wl_len; wi++) {
                    int x = work[wi], ne = nbp_head[x];
                    while (ne != -1) {
                        int y = uf_find(uf, nbp_val[ne]);
                        if (y < w_dfs || y > last_dfs[w_dfs]) node_type[w_dfs] = 4;
                        else if (y != w_dfs && pool_mark[y] != mark_gen) { pool_mark[y] = mark_gen; work[wl_len++] = y; }
                        ne = nbp_next[ne];
                    }
                }
                for (int pi = 0; pi < wl_len; pi++) { int nd = work[pi]; header[nd] = w_dfs; uf[nd] = w_dfs; }
                loops_found++;
            } else if (node_type[w_dfs] == 3) {
                loops_found++;
            }
        }
        total_loops += loops_found;
        int64_t h = loops_found;
        for (int i = 0; i < dfs_cnt; i++) h = (h * 131 + (int64_t)header[i] * 7 + node_type[i]) % mod_v;
        ck = (ck * 31 + h) % mod_v;
    }

    free(cfg); free(number); free(nodes_by_dfs); free(last_dfs); free(header); free(node_type);
    free(uf); free(dfs_stk_node); free(dfs_stk_edge); free(work); free(pool_mark);
    free(bp_head); free(nbp_head); free(bp_val); free(bp_next); free(nbp_val); free(nbp_next);
    printf("%" PRId64 "\n%" PRId64 "\n", total_loops, ck);
    return 0;
}
