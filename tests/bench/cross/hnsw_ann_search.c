#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int64_t l2_sq(const int64_t *vecs, int dim, int a, int b) {
    int64_t s = 0;
    const int64_t *va = vecs + a * dim;
    const int64_t *vb = vecs + b * dim;
    for (int k = 0; k < dim; k++) {
        int64_t d = va[k] - vb[k];
        s += d * d;
    }
    return s;
}

static int64_t l2_sq_q(const int64_t *vecs, const int64_t *q, int q_off, int dim, int a) {
    int64_t s = 0;
    const int64_t *va = vecs + a * dim;
    const int64_t *vq = q + q_off;
    for (int k = 0; k < dim; k++) {
        int64_t d = va[k] - vq[k];
        s += d * d;
    }
    return s;
}

static int search_layer(
    const int64_t *vecs, int dim, const int64_t *q, int q_off, int is_vec_q, int q_node,
    int entry, int lvl, int ef, const int64_t *adj_deg, const int64_t *adj_list,
    int m0, int m_max, int64_t *vis, int64_t vis_gen,
    int *cand_id, int64_t *cand_dist, int *res_id, int64_t *res_dist, int64_t *hops_out
) {
    int64_t d0 = is_vec_q ? l2_sq_q(vecs, q, q_off, dim, entry) : l2_sq(vecs, dim, entry, q_node);
    vis[entry] = vis_gen;
    int cand_n = 1;
    cand_id[0] = entry;
    cand_dist[0] = d0;
    int res_n = 1;
    res_id[0] = entry;
    res_dist[0] = d0;
    int64_t hops = 0;

    while (cand_n > 0) {
        int cur_id = cand_id[0];
        int64_t cur_d = cand_dist[0];
        cand_n--;
        if (cand_n > 0) {
            cand_id[0] = cand_id[cand_n];
            cand_dist[0] = cand_dist[cand_n];
            int p = 0;
            for (;;) {
                int lch = p * 2 + 1;
                if (lch >= cand_n) break;
                int sm = lch;
                int rch = lch + 1;
                if (rch < cand_n) {
                    if (cand_dist[rch] < cand_dist[lch] || (cand_dist[rch] == cand_dist[lch] && cand_id[rch] < cand_id[lch])) {
                        sm = rch;
                    }
                }
                if (cand_dist[p] < cand_dist[sm] || (cand_dist[p] == cand_dist[sm] && cand_id[p] <= cand_id[sm])) break;
                int ti = cand_id[p]; cand_id[p] = cand_id[sm]; cand_id[sm] = ti;
                int64_t td = cand_dist[p]; cand_dist[p] = cand_dist[sm]; cand_dist[sm] = td;
                p = sm;
            }
        }

        int64_t worst_d = res_dist[res_n - 1];
        int worst_id = res_id[res_n - 1];
        if (res_n >= ef && (cur_d > worst_d || (cur_d == worst_d && cur_id > worst_id))) break;

        int slot_off = (lvl == 0) ? (cur_id * m0) : (2048 * m0 + ((lvl - 1) * 2048 + cur_id) * m_max);
        int deg = (int)adj_deg[lvl * 2048 + cur_id];
        for (int k = 0; k < deg; k++) {
            int nb = (int)adj_list[slot_off + k];
            if (vis[nb] != vis_gen) {
                vis[nb] = vis_gen;
                hops++;
                int64_t nd = is_vec_q ? l2_sq_q(vecs, q, q_off, dim, nb) : l2_sq(vecs, dim, nb, q_node);
                worst_d = res_dist[res_n - 1];
                worst_id = res_id[res_n - 1];
                if (res_n < ef || nd < worst_d || (nd == worst_d && nb < worst_id)) {
                    int cp = cand_n;
                    cand_id[cp] = nb;
                    cand_dist[cp] = nd;
                    cand_n++;
                    while (cp > 0) {
                        int par = (cp - 1) / 2;
                        if (cand_dist[par] < cand_dist[cp] || (cand_dist[par] == cand_dist[cp] && cand_id[par] <= cand_id[cp])) break;
                        int ti = cand_id[par]; cand_id[par] = cand_id[cp]; cand_id[cp] = ti;
                        int64_t td = cand_dist[par]; cand_dist[par] = cand_dist[cp]; cand_dist[cp] = td;
                        cp = par;
                    }
                    int pos = res_n;
                    if (res_n < ef) res_n++;
                    else pos = res_n - 1;
                    while (pos > 0) {
                        int64_t pd = res_dist[pos - 1];
                        int pi = res_id[pos - 1];
                        if (nd < pd || (nd == pd && nb < pi)) {
                            res_dist[pos] = pd;
                            res_id[pos] = pi;
                            pos--;
                        } else {
                            break;
                        }
                    }
                    res_dist[pos] = nd;
                    res_id[pos] = nb;
                }
            }
        }
    }
    *hops_out += hops;
    return res_n;
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    const int n_nodes = 2048, dim = 16, m_max = 8, m0 = 16, ef_const = 16, ef_search = 24, n_levels = 4, n_queries = 1600;
    int64_t rng = 31415926LL;

    int64_t *vecs = (int64_t *)malloc((size_t)(n_nodes * dim) * sizeof(int64_t));
    for (int i = 0; i < n_nodes * dim; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        vecs[i] = (rng & 255) - 128;
    }
    int *node_lvl = (int *)malloc((size_t)n_nodes * sizeof(int));
    for (int i = 0; i < n_nodes; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        int r = (int)((rng >> 8) & 63);
        node_lvl[i] = (r == 0) ? 3 : (r <= 3) ? 2 : (r <= 15) ? 1 : 0;
    }

    int64_t *adj_deg = (int64_t *)calloc((size_t)(n_levels * n_nodes), sizeof(int64_t));
    int64_t *adj_list = (int64_t *)calloc((size_t)(n_nodes * m0 + 3 * n_nodes * m_max), sizeof(int64_t));
    int64_t *vis = (int64_t *)calloc((size_t)n_nodes, sizeof(int64_t));
    int64_t vis_gen = 0;
    int *cand_id = (int *)malloc((size_t)n_nodes * sizeof(int));
    int64_t *cand_dist = (int64_t *)malloc((size_t)n_nodes * sizeof(int64_t));
    int *res_id = (int *)malloc((size_t)n_nodes * sizeof(int));
    int64_t *res_dist = (int64_t *)malloc((size_t)n_nodes * sizeof(int64_t));
    int64_t dummy_q[16] = {0};

    int entry = 0, max_lvl = node_lvl[0];
    int64_t total_hops = 0;

    for (int u = 1; u < n_nodes; u++) {
        int ulvl = node_lvl[u];
        int cur = entry;
        int64_t cur_d = l2_sq(vecs, dim, cur, u);
        for (int lv = max_lvl; lv > ulvl; lv--) {
            int changed = 1;
            while (changed) {
                changed = 0;
                int slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                int deg = (int)adj_deg[lv * n_nodes + cur];
                for (int k = 0; k < deg; k++) {
                    int nb = (int)adj_list[slot_off + k];
                    total_hops++;
                    int64_t nd = l2_sq(vecs, dim, nb, u);
                    if (nd < cur_d || (nd == cur_d && nb < cur)) {
                        cur_d = nd; cur = nb; changed = 1;
                    }
                }
            }
        }
        int top_l = (ulvl < max_lvl) ? ulvl : max_lvl;
        for (int lv = top_l; lv >= 0; lv--) {
            vis_gen++;
            int res_n = search_layer(
                vecs, dim, dummy_q, 0, 0, u, cur, lv, ef_const,
                adj_deg, adj_list, m0, m_max, vis, vis_gen,
                cand_id, cand_dist, res_id, res_dist, &total_hops
            );
            int m_lim = (lv == 0) ? m0 : m_max;
            int take = (res_n < m_lim) ? res_n : m_lim;
            int u_off = (lv == 0) ? (u * m0) : (n_nodes * m0 + ((lv - 1) * n_nodes + u) * m_max);
            for (int k = 0; k < take; k++) {
                int nb = res_id[k];
                adj_list[u_off + k] = nb;
                adj_deg[lv * n_nodes + u] = k + 1;
                int nb_off = (lv == 0) ? (nb * m0) : (n_nodes * m0 + ((lv - 1) * n_nodes + nb) * m_max);
                int nb_deg = (int)adj_deg[lv * n_nodes + nb];
                if (nb_deg < m_lim) {
                    adj_list[nb_off + nb_deg] = u;
                    adj_deg[lv * n_nodes + nb] = nb_deg + 1;
                } else {
                    int64_t du = l2_sq(vecs, dim, nb, u);
                    int worst_idx = -1;
                    int64_t worst_val = du;
                    for (int j = 0; j < nb_deg; j++) {
                        int64_t dj = l2_sq(vecs, dim, nb, (int)adj_list[nb_off + j]);
                        if (dj > worst_val) { worst_val = dj; worst_idx = j; }
                    }
                    if (worst_idx >= 0) adj_list[nb_off + worst_idx] = u;
                }
            }
            if (res_n > 0) cur = res_id[0];
        }
        if (ulvl > max_lvl) { max_lvl = ulvl; entry = u; }
    }

    int64_t *queries = (int64_t *)malloc((size_t)(n_queries * dim) * sizeof(int64_t));
    for (int i = 0; i < n_queries * dim; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        queries[i] = (rng & 255) - 128;
    }

    int64_t ck = 0;
    for (int qi = 0; qi < n_queries; qi++) {
        int q_off = qi * dim;
        int cur = entry;
        int64_t cur_d = l2_sq_q(vecs, queries, q_off, dim, cur);
        for (int lv = max_lvl; lv > 0; lv--) {
            int changed = 1;
            while (changed) {
                changed = 0;
                int slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                int deg = (int)adj_deg[lv * n_nodes + cur];
                for (int k = 0; k < deg; k++) {
                    int nb = (int)adj_list[slot_off + k];
                    total_hops++;
                    int64_t nd = l2_sq_q(vecs, queries, q_off, dim, nb);
                    if (nd < cur_d || (nd == cur_d && nb < cur)) {
                        cur_d = nd; cur = nb; changed = 1;
                    }
                }
            }
        }
        vis_gen++;
        int res_n = search_layer(
            vecs, dim, queries, q_off, 1, 0, cur, 0, ef_search,
            adj_deg, adj_list, m0, m_max, vis, vis_gen,
            cand_id, cand_dist, res_id, res_dist, &total_hops
        );
        int top_k = (res_n < 8) ? res_n : 8;
        int64_t h = 0;
        for (int k = 0; k < top_k; k++) {
            h = (h * 131 + (int64_t)res_id[k] * 17 + (res_dist[k] & 65535)) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }

    free(vecs); free(node_lvl); free(adj_deg); free(adj_list);
    free(vis); free(cand_id); free(cand_dist); free(res_id); free(res_dist); free(queries);
    printf("%" PRId64 "\n%" PRId64 "\n", total_hops, ck);
    return 0;
}
