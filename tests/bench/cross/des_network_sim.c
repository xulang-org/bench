#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int64_t *ev_t, *ev_id;
static int *ev_node, *ev_dst, *ev_hops;
static int hsz = 0;

static inline int heap_less(int i, int j) {
    if (ev_t[i] != ev_t[j]) return ev_t[i] < ev_t[j];
    return ev_id[i] < ev_id[j];
}

static inline void heap_push(int64_t t, int64_t id, int nd, int dst, int hops) {
    int idx = hsz++;
    ev_t[idx] = t; ev_id[idx] = id; ev_node[idx] = nd; ev_dst[idx] = dst; ev_hops[idx] = hops;
    while (idx > 0) {
        int par = (idx - 1) / 2;
        if (!heap_less(idx, par)) break;
        int64_t tt = ev_t[par], ti = ev_id[par]; int tn = ev_node[par], td = ev_dst[par], tl = ev_hops[par];
        ev_t[par] = ev_t[idx]; ev_id[par] = ev_id[idx]; ev_node[par] = ev_node[idx]; ev_dst[par] = ev_dst[idx]; ev_hops[par] = ev_hops[idx];
        ev_t[idx] = tt; ev_id[idx] = ti; ev_node[idx] = tn; ev_dst[idx] = td; ev_hops[idx] = tl;
        idx = par;
    }
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_nodes = 32, n_pkts = 65000, max_ev = 65536;
    int64_t link_free[128] = {0};
    ev_t = (int64_t *)malloc((size_t)max_ev * sizeof(int64_t));
    ev_id = (int64_t *)malloc((size_t)max_ev * sizeof(int64_t));
    ev_node = (int *)malloc((size_t)max_ev * sizeof(int));
    ev_dst = (int *)malloc((size_t)max_ev * sizeof(int));
    ev_hops = (int *)malloc((size_t)max_ev * sizeof(int));

    int64_t rng = 123987456;
    for (int i = 0; i < 32; i++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int dst = (i + 5 + (int)(rng % 27)) & 31;
        heap_push((int64_t)(i * 7) + (rng & 15), i, i, dst, 0);
    }

    int next_pid = 32;
    int64_t delivered = 0, total_hops = 0, ck = 0;
    while (hsz > 0) {
        int64_t now = ev_t[0], id = ev_id[0];
        int cur = ev_node[0], dst = ev_dst[0], hops = ev_hops[0];
        hsz--;
        if (hsz > 0) {
            ev_t[0] = ev_t[hsz]; ev_id[0] = ev_id[hsz];
            ev_node[0] = ev_node[hsz]; ev_dst[0] = ev_dst[hsz]; ev_hops[0] = ev_hops[hsz];
            int p = 0;
            for (;;) {
                int lch = p * 2 + 1;
                if (lch >= hsz) break;
                int sm = lch, rch = lch + 1;
                if (rch < hsz && heap_less(rch, lch)) sm = rch;
                if (!heap_less(sm, p)) break;
                int64_t tt = ev_t[p], ti = ev_id[p]; int tn = ev_node[p], td = ev_dst[p], tl = ev_hops[p];
                ev_t[p] = ev_t[sm]; ev_id[p] = ev_id[sm]; ev_node[p] = ev_node[sm]; ev_dst[p] = ev_dst[sm]; ev_hops[p] = ev_hops[sm];
                ev_t[sm] = tt; ev_id[sm] = ti; ev_node[sm] = tn; ev_dst[sm] = td; ev_hops[sm] = tl;
                p = sm;
            }
        }

        if (hops == 0 && next_pid < n_pkts) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int ndst = (cur + 3 + (int)(rng % 29)) & 31;
            int64_t dt = 8 + ((rng >> 8) & 15);
            heap_push(now + dt, next_pid++, cur, ndst, 0);
        }

        if (cur == dst) {
            delivered++;
            total_hops += hops;
            ck = (ck * 31 + id + (int64_t)hops * 17 + (now & 4095)) % mod_v;
        } else {
            int cr = cur >> 3, cc = cur & 7, dr = dst >> 3, dc = dst & 7;
            int dir, nxt;
            if (cc < dc) { dir = 3; nxt = cur + 1; }
            else if (cc > dc) { dir = 2; nxt = cur - 1; }
            else if (cr < dr) { dir = 1; nxt = cur + 8; }
            else { dir = 0; nxt = cur - 8; }
            int lidx = cur * 4 + dir;
            int64_t tx_start = (link_free[lidx] > now) ? link_free[lidx] : now;
            int64_t tx_done = tx_start + 3 + (id & 3);
            link_free[lidx] = tx_done;
            heap_push(tx_done + 5, id, nxt, dst, hops + 1);
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", delivered, (ck * 13 + total_hops) % mod_v);
    free(ev_t); free(ev_id); free(ev_node); free(ev_dst); free(ev_hops);
    return 0;
}
