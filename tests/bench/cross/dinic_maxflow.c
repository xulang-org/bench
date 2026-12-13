#include <stdint.h>
#include <stdio.h>

enum {
    MOD_V = 1000000007,
    N_VERTS = 512,
    SRC = 0,
    SINK = 511,
    LAYERS = 15,
    PER = 34,
    MAX_EDGES = 6600
};

static const int64_t INF_CAP = 1000000000000LL;

static int32_t g_head[N_VERTS];
static int32_t g_to[MAX_EDGES];
static int64_t g_cap[MAX_EDGES];
static int32_t g_nxt[MAX_EDGES];
static int32_t g_level[N_VERTS];
static int32_t g_q[N_VERTS];
static int32_t g_cur[N_VERTS];
static int32_t g_ecnt = 0;

static void add_edge(int32_t u, int32_t v, int64_t c) {
    int32_t e = g_ecnt;
    g_to[e] = v;
    g_cap[e] = c;
    g_nxt[e] = g_head[u];
    g_head[u] = e;
    int32_t e2 = e + 1;
    g_to[e2] = u;
    g_cap[e2] = 0;
    g_nxt[e2] = g_head[v];
    g_head[v] = e2;
    g_ecnt = e + 2;
}

static int64_t dinic_dfs(int32_t u, int64_t pushed) {
    if (u == SINK || pushed == 0) return pushed;
    int32_t e = g_cur[u];
    while (e != -1) {
        g_cur[u] = e;
        if (g_cap[e] > 0) {
            int32_t v = g_to[e];
            if (g_level[v] == g_level[u] + 1) {
                int64_t mn = pushed < g_cap[e] ? pushed : g_cap[e];
                int64_t tr = dinic_dfs(v, mn);
                if (tr > 0) {
                    g_cap[e] -= tr;
                    g_cap[e ^ 1] += tr;
                    return tr;
                }
            }
        }
        e = g_nxt[e];
    }
    return 0;
}

int main(void) {
    int64_t total_flow = 0;
    int64_t ck = 0;

    for (int32_t g = 0; g < 64; g++) {
        int64_t rng = (1234567LL + (int64_t)g * 1000003LL) & 2147483647LL;
        g_ecnt = 0;
        for (int32_t i = 0; i < N_VERTS; i++) g_head[i] = -1;

        for (int32_t j = 0; j < PER; j++) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            add_edge(SRC, 1 + j, 80 + ((rng >> 8) % 320));
        }

        for (int32_t L = 0; L < LAYERS; L++) {
            int32_t base = 1 + L * PER;
            for (int32_t j = 0; j < PER; j++) {
                int32_t u = base + j;
                if (L + 1 < LAYERS) {
                    int32_t nbase = 1 + (L + 1) * PER;
                    for (int32_t k = 0; k < 5; k++) {
                        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                        int32_t dst = (int32_t)((j + k * 7 + ((rng >> 16) % 5)) % PER);
                        add_edge(u, nbase + dst, 12 + ((rng >> 8) % 110));
                    }
                }
                if (L + 2 < LAYERS && (j & 1) == 0) {
                    int32_t sbase = 1 + (L + 2) * PER;
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    int32_t dst = (int32_t)((j + 11 + ((rng >> 16) % 7)) % PER);
                    add_edge(u, sbase + dst, 15 + ((rng >> 8) % 60));
                }
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                add_edge(u, base + ((j + 1) % PER), 5 + ((rng >> 8) % 45));
            }
        }

        int32_t lbase = 1 + (LAYERS - 1) * PER;
        for (int32_t j = 0; j < PER; j++) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            add_edge(lbase + j, SINK, 80 + ((rng >> 8) % 320));
        }

        int64_t flow = 0;
        int64_t phases = 0;
        while (1) {
            for (int32_t i = 0; i < N_VERTS; i++) g_level[i] = -1;
            g_level[SRC] = 0;
            int32_t qh = 0, qt = 1;
            g_q[0] = SRC;
            while (qh < qt) {
                int32_t u = g_q[qh++];
                for (int32_t e = g_head[u]; e != -1; e = g_nxt[e]) {
                    if (g_cap[e] > 0) {
                        int32_t v = g_to[e];
                        if (g_level[v] < 0) {
                            g_level[v] = g_level[u] + 1;
                            g_q[qt++] = v;
                        }
                    }
                }
            }
            if (g_level[SINK] < 0) break;
            phases += 1;
            for (int32_t i = 0; i < N_VERTS; i++) g_cur[i] = g_head[i];
            while (1) {
                int64_t p = dinic_dfs(SRC, INF_CAP);
                if (p == 0) break;
                flow += p;
            }
        }
        total_flow += flow;
        ck = (ck * 31 + flow * 17 + phases * 7) % MOD_V;
    }

    printf("%lld\n%lld\n", (long long)total_flow, (long long)ck);
    return 0;
}
