#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <memory>
#include <vector>

namespace {

constexpr int kMaxN = 2048;
constexpr int kMaxE = 8192;

struct HavlakCFG {
    std::array<int, kMaxN> out_head{};
    std::array<int, kMaxE> out_to{};
    std::array<int, kMaxE> out_next{};
    int out_cnt = 0;

    std::array<int, kMaxN> in_head{};
    std::array<int, kMaxE> in_from{};
    std::array<int, kMaxE> in_next{};
    int in_cnt = 0;

    int n_nodes = 0;

    HavlakCFG() {
        out_head.fill(-1);
        in_head.fill(-1);
        out_next.fill(-1);
        in_next.fill(-1);
    }

    void add_edge(int u, int v) {
        size_t oe = static_cast<size_t>(out_cnt++);
        out_to[oe] = v;
        out_next[oe] = out_head[static_cast<size_t>(u)];
        out_head[static_cast<size_t>(u)] = static_cast<int>(oe);

        size_t ie = static_cast<size_t>(in_cnt++);
        in_from[ie] = u;
        in_next[ie] = in_head[static_cast<size_t>(v)];
        in_head[static_cast<size_t>(v)] = static_cast<int>(ie);

        if (u + 1 > n_nodes) n_nodes = u + 1;
        if (v + 1 > n_nodes) n_nodes = v + 1;
    }

    int build_diamond(int s) {
        add_edge(s, s + 1);
        add_edge(s, s + 2);
        add_edge(s + 1, s + 3);
        add_edge(s + 2, s + 3);
        return s + 3;
    }

    int build_straight(int s, int n) {
        for (int i = 0; i < n; ++i) add_edge(s + i, s + i + 1);
        return s + n;
    }

    int build_base_loop(int from_n) {
        int header = build_straight(from_n, 1);
        int d1 = build_diamond(header);
        int d11 = build_straight(d1, 1);
        int d2 = build_diamond(d11);
        int footer = build_straight(d2, 1);
        add_edge(d2, d11);
        add_edge(d1, header);
        add_edge(footer, from_n);
        return build_straight(footer, 1);
    }
};

int uf_find(std::vector<int>& uf, int x) {
    int r = x;
    while (uf[static_cast<size_t>(r)] != r) r = uf[static_cast<size_t>(r)];
    int c = x;
    while (c != r) {
        int nx = uf[static_cast<size_t>(c)];
        uf[static_cast<size_t>(c)] = r;
        c = nx;
    }
    return r;
}

}  // namespace

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    auto cfg = std::make_unique<HavlakCFG>();

    cfg->add_edge(0, 2);
    for (int par = 0; par < 8; ++par) {
        int cur = 2;
        for (int i = 0; i < 6; ++i) cur = cfg->build_base_loop(cur);
        int ns = cfg->n_nodes;
        cfg->add_edge(cur, ns);
        int d = cfg->build_diamond(ns);
        cfg->add_edge(d, 3);
    }
    cfg->add_edge(cfg->n_nodes - 1, 1);

    size_t n = static_cast<size_t>(cfg->n_nodes);
    std::vector<int> number(n);
    std::vector<int> nodes_by_dfs(n);
    std::vector<int> last_dfs(n);
    std::vector<int> header(n);
    std::vector<int> node_type(n);
    std::vector<int> uf(n);
    std::vector<int> dfs_stk_node(n);
    std::vector<int> dfs_stk_edge(n);
    std::vector<int> work(n);
    std::vector<int> pool_mark(n);
    std::vector<int> bp_head(n);
    std::vector<int> nbp_head(n);
    std::vector<int> bp_val(kMaxE);
    std::vector<int> bp_next(kMaxE);
    std::vector<int> nbp_val(kMaxE);
    std::vector<int> nbp_next(kMaxE);

    int64_t total_loops = 0;
    int64_t ck = 0;
    for (int rep = 0; rep < 500; ++rep) {
        for (size_t i = 0; i < n; ++i) {
            number[i] = -1;
            last_dfs[i] = -1;
            header[i] = 0;
            node_type[i] = 1;
            uf[i] = static_cast<int>(i);
            bp_head[i] = -1;
            nbp_head[i] = -1;
            pool_mark[i] = 0;
        }
        node_type[0] = 0;
        number[0] = 0;
        nodes_by_dfs[0] = 0;
        int dfs_cnt = 1;
        int sp = 1;
        dfs_stk_node[0] = 0;
        dfs_stk_edge[0] = cfg->out_head[0];
        while (sp > 0) {
            int u = dfs_stk_node[static_cast<size_t>(sp - 1)];
            int e = dfs_stk_edge[static_cast<size_t>(sp - 1)];
            if (e != -1) {
                dfs_stk_edge[static_cast<size_t>(sp - 1)] = cfg->out_next[static_cast<size_t>(e)];
                int v = cfg->out_to[static_cast<size_t>(e)];
                if (number[static_cast<size_t>(v)] == -1) {
                    number[static_cast<size_t>(v)] = dfs_cnt;
                    nodes_by_dfs[static_cast<size_t>(dfs_cnt++)] = v;
                    dfs_stk_node[static_cast<size_t>(sp)] = v;
                    dfs_stk_edge[static_cast<size_t>(sp)] = cfg->out_head[static_cast<size_t>(v)];
                    ++sp;
                }
            } else {
                last_dfs[static_cast<size_t>(u)] = dfs_cnt - 1;
                --sp;
            }
        }

        int bp_cnt = 0;
        int nbp_cnt = 0;
        for (int w_dfs = 0; w_dfs < dfs_cnt; ++w_dfs) {
            int w = nodes_by_dfs[static_cast<size_t>(w_dfs)];
            int ie = cfg->in_head[static_cast<size_t>(w)];
            while (ie != -1) {
                int v = cfg->in_from[static_cast<size_t>(ie)];
                if (number[static_cast<size_t>(v)] != -1) {
                    int vn = number[static_cast<size_t>(v)];
                    if (w_dfs <= vn && vn <= last_dfs[static_cast<size_t>(w)]) {
                        bp_val[static_cast<size_t>(bp_cnt)] = vn;
                        bp_next[static_cast<size_t>(bp_cnt)] = bp_head[static_cast<size_t>(w_dfs)];
                        bp_head[static_cast<size_t>(w_dfs)] = bp_cnt++;
                    } else {
                        nbp_val[static_cast<size_t>(nbp_cnt)] = vn;
                        nbp_next[static_cast<size_t>(nbp_cnt)] = nbp_head[static_cast<size_t>(w_dfs)];
                        nbp_head[static_cast<size_t>(w_dfs)] = nbp_cnt++;
                    }
                }
                ie = cfg->in_next[static_cast<size_t>(ie)];
            }
        }

        int64_t loops_found = 0;
        int mark_gen = 0;
        for (int w_dfs = dfs_cnt - 1; w_dfs >= 0; --w_dfs) {
            int node_pool_cnt = 0;
            int be = bp_head[static_cast<size_t>(w_dfs)];
            while (be != -1) {
                int v_dfs = bp_val[static_cast<size_t>(be)];
                if (v_dfs != w_dfs) {
                    ++mark_gen;
                    work[static_cast<size_t>(node_pool_cnt++)] = uf_find(uf, v_dfs);
                } else {
                    node_type[static_cast<size_t>(w_dfs)] = 3;
                }
                be = bp_next[static_cast<size_t>(be)];
            }
            if (node_pool_cnt > 0) {
                ++mark_gen;
                int wl_len = 0;
                for (int pi = 0; pi < node_pool_cnt; ++pi) {
                    int nd = work[static_cast<size_t>(pi)];
                    if (pool_mark[static_cast<size_t>(nd)] != mark_gen) {
                        pool_mark[static_cast<size_t>(nd)] = mark_gen;
                        work[static_cast<size_t>(wl_len++)] = nd;
                    }
                }
                node_type[static_cast<size_t>(w_dfs)] = 2;
                for (int wi = 0; wi < wl_len; ++wi) {
                    int x = work[static_cast<size_t>(wi)];
                    int ne = nbp_head[static_cast<size_t>(x)];
                    while (ne != -1) {
                        int y = uf_find(uf, nbp_val[static_cast<size_t>(ne)]);
                        if (y < w_dfs || y > last_dfs[static_cast<size_t>(w_dfs)]) {
                            node_type[static_cast<size_t>(w_dfs)] = 4;
                        } else if (y != w_dfs && pool_mark[static_cast<size_t>(y)] != mark_gen) {
                            pool_mark[static_cast<size_t>(y)] = mark_gen;
                            work[static_cast<size_t>(wl_len++)] = y;
                        }
                        ne = nbp_next[static_cast<size_t>(ne)];
                    }
                }
                for (int pi = 0; pi < wl_len; ++pi) {
                    int nd = work[static_cast<size_t>(pi)];
                    header[static_cast<size_t>(nd)] = w_dfs;
                    uf[static_cast<size_t>(nd)] = w_dfs;
                }
                ++loops_found;
            } else if (node_type[static_cast<size_t>(w_dfs)] == 3) {
                ++loops_found;
            }
        }
        total_loops += loops_found;
        int64_t h = loops_found;
        for (int i = 0; i < dfs_cnt; ++i) {
            h = (h * 131 + static_cast<int64_t>(header[static_cast<size_t>(i)]) * 7 +
                 node_type[static_cast<size_t>(i)]) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_loops), static_cast<long long>(ck));
    return 0;
}
