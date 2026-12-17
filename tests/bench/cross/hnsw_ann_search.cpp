#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

int64_t l2_sq(const int64_t* vecs, int dim, int a, int b) {
    int64_t s = 0;
    const int64_t* va = vecs + static_cast<size_t>(a) * dim;
    const int64_t* vb = vecs + static_cast<size_t>(b) * dim;
    for (int k = 0; k < dim; ++k) {
        int64_t d = va[k] - vb[k];
        s += d * d;
    }
    return s;
}

int64_t l2_sq_q(const int64_t* vecs, const int64_t* q, int q_off, int dim, int a) {
    int64_t s = 0;
    const int64_t* va = vecs + static_cast<size_t>(a) * dim;
    const int64_t* vq = q + q_off;
    for (int k = 0; k < dim; ++k) {
        int64_t d = va[k] - vq[k];
        s += d * d;
    }
    return s;
}

int search_layer(
    const int64_t* vecs, int dim, const int64_t* q, int q_off, bool is_vec_q, int q_node,
    int entry, int lvl, int ef, const int64_t* adj_deg, const int64_t* adj_list,
    int m0, int m_max, int64_t* vis, int64_t vis_gen,
    int* cand_id, int64_t* cand_dist, int* res_id, int64_t* res_dist, int64_t& hops_out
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
        --cand_n;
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
                    if (cand_dist[rch] < cand_dist[lch] ||
                        (cand_dist[rch] == cand_dist[lch] && cand_id[rch] < cand_id[lch])) {
                        sm = rch;
                    }
                }
                if (cand_dist[p] < cand_dist[sm] ||
                    (cand_dist[p] == cand_dist[sm] && cand_id[p] <= cand_id[sm])) {
                    break;
                }
                std::swap(cand_id[p], cand_id[sm]);
                std::swap(cand_dist[p], cand_dist[sm]);
                p = sm;
            }
        }

        int64_t worst_d = res_dist[res_n - 1];
        int worst_id = res_id[res_n - 1];
        if (res_n >= ef && (cur_d > worst_d || (cur_d == worst_d && cur_id > worst_id))) break;

        int slot_off = (lvl == 0) ? (cur_id * m0) : (2048 * m0 + ((lvl - 1) * 2048 + cur_id) * m_max);
        int deg = static_cast<int>(adj_deg[lvl * 2048 + cur_id]);
        for (int k = 0; k < deg; ++k) {
            int nb = static_cast<int>(adj_list[slot_off + k]);
            if (vis[nb] != vis_gen) {
                vis[nb] = vis_gen;
                ++hops;
                int64_t nd = is_vec_q ? l2_sq_q(vecs, q, q_off, dim, nb) : l2_sq(vecs, dim, nb, q_node);
                worst_d = res_dist[res_n - 1];
                worst_id = res_id[res_n - 1];
                if (res_n < ef || nd < worst_d || (nd == worst_d && nb < worst_id)) {
                    int cp = cand_n++;
                    cand_id[cp] = nb;
                    cand_dist[cp] = nd;
                    while (cp > 0) {
                        int par = (cp - 1) / 2;
                        if (cand_dist[par] < cand_dist[cp] ||
                            (cand_dist[par] == cand_dist[cp] && cand_id[par] <= cand_id[cp])) {
                            break;
                        }
                        std::swap(cand_id[par], cand_id[cp]);
                        std::swap(cand_dist[par], cand_dist[cp]);
                        cp = par;
                    }
                    int pos = res_n;
                    if (res_n < ef) ++res_n;
                    else pos = res_n - 1;
                    while (pos > 0) {
                        int64_t pd = res_dist[pos - 1];
                        int pi = res_id[pos - 1];
                        if (nd < pd || (nd == pd && nb < pi)) {
                            res_dist[pos] = pd;
                            res_id[pos] = pi;
                            --pos;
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
    hops_out += hops;
    return res_n;
}

}  // namespace

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    constexpr int n_nodes = 2048;
    constexpr int dim = 16;
    constexpr int m_max = 8;
    constexpr int m0 = 16;
    constexpr int ef_const = 16;
    constexpr int ef_search = 24;
    constexpr int n_levels = 4;
    constexpr int n_queries = 1600;

    uint64_t rng = 31415926ULL;

    std::vector<int64_t> vecs(static_cast<size_t>(n_nodes * dim));
    for (int i = 0; i < n_nodes * dim; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        vecs[static_cast<size_t>(i)] = static_cast<int64_t>(rng & 255ULL) - 128;
    }

    std::vector<int> node_lvl(static_cast<size_t>(n_nodes));
    for (int i = 0; i < n_nodes; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        int r = static_cast<int>((rng >> 8) & 63ULL);
        node_lvl[static_cast<size_t>(i)] = (r == 0) ? 3 : (r <= 3) ? 2 : (r <= 15) ? 1 : 0;
    }

    std::vector<int64_t> adj_deg(static_cast<size_t>(n_levels * n_nodes), 0);
    std::vector<int64_t> adj_list(static_cast<size_t>(n_nodes * m0 + 3 * n_nodes * m_max), 0);
    std::vector<int64_t> vis(static_cast<size_t>(n_nodes), 0);
    int64_t vis_gen = 0;
    std::vector<int> cand_id(static_cast<size_t>(n_nodes));
    std::vector<int64_t> cand_dist(static_cast<size_t>(n_nodes));
    std::vector<int> res_id(static_cast<size_t>(n_nodes));
    std::vector<int64_t> res_dist(static_cast<size_t>(n_nodes));
    std::array<int64_t, 16> dummy_q{};

    int entry = 0;
    int max_lvl = node_lvl[0];
    int64_t total_hops = 0;

    for (int u = 1; u < n_nodes; ++u) {
        int ulvl = node_lvl[static_cast<size_t>(u)];
        int cur = entry;
        int64_t cur_d = l2_sq(vecs.data(), dim, cur, u);
        for (int lv = max_lvl; lv > ulvl; --lv) {
            bool changed = true;
            while (changed) {
                changed = false;
                int slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                int deg = static_cast<int>(adj_deg[static_cast<size_t>(lv * n_nodes + cur)]);
                for (int k = 0; k < deg; ++k) {
                    int nb = static_cast<int>(adj_list[static_cast<size_t>(slot_off + k)]);
                    ++total_hops;
                    int64_t nd = l2_sq(vecs.data(), dim, nb, u);
                    if (nd < cur_d || (nd == cur_d && nb < cur)) {
                        cur_d = nd;
                        cur = nb;
                        changed = true;
                    }
                }
            }
        }
        int top_l = (ulvl < max_lvl) ? ulvl : max_lvl;
        for (int lv = top_l; lv >= 0; --lv) {
            ++vis_gen;
            int res_n = search_layer(
                vecs.data(), dim, dummy_q.data(), 0, false, u, cur, lv, ef_const,
                adj_deg.data(), adj_list.data(), m0, m_max, vis.data(), vis_gen,
                cand_id.data(), cand_dist.data(), res_id.data(), res_dist.data(), total_hops
            );
            int m_lim = (lv == 0) ? m0 : m_max;
            int take = (res_n < m_lim) ? res_n : m_lim;
            int u_off = (lv == 0) ? (u * m0) : (n_nodes * m0 + ((lv - 1) * n_nodes + u) * m_max);
            for (int k = 0; k < take; ++k) {
                int nb = res_id[static_cast<size_t>(k)];
                adj_list[static_cast<size_t>(u_off + k)] = nb;
                adj_deg[static_cast<size_t>(lv * n_nodes + u)] = k + 1;
                int nb_off = (lv == 0) ? (nb * m0) : (n_nodes * m0 + ((lv - 1) * n_nodes + nb) * m_max);
                int nb_deg = static_cast<int>(adj_deg[static_cast<size_t>(lv * n_nodes + nb)]);
                if (nb_deg < m_lim) {
                    adj_list[static_cast<size_t>(nb_off + nb_deg)] = u;
                    adj_deg[static_cast<size_t>(lv * n_nodes + nb)] = nb_deg + 1;
                } else {
                    int64_t du = l2_sq(vecs.data(), dim, nb, u);
                    int worst_idx = -1;
                    int64_t worst_val = du;
                    for (int j = 0; j < nb_deg; ++j) {
                        int64_t dj = l2_sq(vecs.data(), dim, nb,
                                           static_cast<int>(adj_list[static_cast<size_t>(nb_off + j)]));
                        if (dj > worst_val) {
                            worst_val = dj;
                            worst_idx = j;
                        }
                    }
                    if (worst_idx >= 0) adj_list[static_cast<size_t>(nb_off + worst_idx)] = u;
                }
            }
            if (res_n > 0) cur = res_id[0];
        }
        if (ulvl > max_lvl) {
            max_lvl = ulvl;
            entry = u;
        }
    }

    std::vector<int64_t> queries(static_cast<size_t>(n_queries * dim));
    for (int i = 0; i < n_queries * dim; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        queries[static_cast<size_t>(i)] = static_cast<int64_t>(rng & 255ULL) - 128;
    }

    int64_t ck = 0;
    for (int qi = 0; qi < n_queries; ++qi) {
        int q_off = qi * dim;
        int cur = entry;
        int64_t cur_d = l2_sq_q(vecs.data(), queries.data(), q_off, dim, cur);
        for (int lv = max_lvl; lv > 0; --lv) {
            bool changed = true;
            while (changed) {
                changed = false;
                int slot_off = n_nodes * m0 + ((lv - 1) * n_nodes + cur) * m_max;
                int deg = static_cast<int>(adj_deg[static_cast<size_t>(lv * n_nodes + cur)]);
                for (int k = 0; k < deg; ++k) {
                    int nb = static_cast<int>(adj_list[static_cast<size_t>(slot_off + k)]);
                    ++total_hops;
                    int64_t nd = l2_sq_q(vecs.data(), queries.data(), q_off, dim, nb);
                    if (nd < cur_d || (nd == cur_d && nb < cur)) {
                        cur_d = nd;
                        cur = nb;
                        changed = true;
                    }
                }
            }
        }
        ++vis_gen;
        int res_n = search_layer(
            vecs.data(), dim, queries.data(), q_off, true, 0, cur, 0, ef_search,
            adj_deg.data(), adj_list.data(), m0, m_max, vis.data(), vis_gen,
            cand_id.data(), cand_dist.data(), res_id.data(), res_dist.data(), total_hops
        );
        int top_k = (res_n < 8) ? res_n : 8;
        int64_t h = 0;
        for (int k = 0; k < top_k; ++k) {
            h = (h * 131 + static_cast<int64_t>(res_id[static_cast<size_t>(k)]) * 17 +
                 (res_dist[static_cast<size_t>(k)] & 65535)) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_hops), static_cast<long long>(ck));
    return 0;
}
