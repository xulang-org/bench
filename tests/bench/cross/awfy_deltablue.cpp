#include <array>
#include <cstdint>
#include <cstdio>
#include <memory>

namespace {

constexpr int kMaxV = 512;
constexpr int kMaxC = 1024;
constexpr int kMaxAdj = 2048;

struct DBState {
    std::array<int64_t, kMaxV> v_val{};
    std::array<int64_t, kMaxV> v_det{};
    std::array<int64_t, kMaxV> v_mark{};
    std::array<int64_t, kMaxV> v_walk{};
    std::array<int64_t, kMaxV> v_stay{};
    std::array<int64_t, kMaxV> v_c_head{};
    int v_cnt = 0;

    std::array<int64_t, kMaxC> c_kind{};
    std::array<int64_t, kMaxC> c_str{};
    std::array<int64_t, kMaxC> c_dir{};
    std::array<int64_t, kMaxC> c_sat{};
    std::array<int64_t, kMaxC> c_v1{};
    std::array<int64_t, kMaxC> c_v2{};
    std::array<int64_t, kMaxC> c_scale{};
    std::array<int64_t, kMaxC> c_off{};
    int c_cnt = 0;

    std::array<int64_t, kMaxAdj> adj_c{};
    std::array<int64_t, kMaxAdj> adj_next{};
    int adj_cnt = 0;
    int64_t mark_gen = 0;

    void init() {
        v_cnt = 0;
        c_cnt = 0;
        adj_cnt = 0;
        mark_gen = 0;
        v_val.fill(0);
        v_det.fill(-1);
        v_mark.fill(0);
        v_walk.fill(6);
        v_stay.fill(1);
        v_c_head.fill(-1);
        c_kind.fill(0);
        c_str.fill(0);
        c_dir.fill(0);
        c_sat.fill(0);
        c_v1.fill(-1);
        c_v2.fill(-1);
        c_scale.fill(-1);
        c_off.fill(-1);
        adj_c.fill(-1);
        adj_next.fill(-1);
    }

    int64_t add_var(int64_t val) {
        size_t id = static_cast<size_t>(v_cnt++);
        v_val[id] = val;
        v_det[id] = -1;
        v_mark[id] = 0;
        v_walk[id] = 6;
        v_stay[id] = 1;
        v_c_head[id] = -1;
        return static_cast<int64_t>(id);
    }

    void link_vc(int64_t v, int64_t c) {
        size_t idx = static_cast<size_t>(adj_cnt++);
        adj_c[idx] = c;
        adj_next[idx] = v_c_head[static_cast<size_t>(v)];
        v_c_head[static_cast<size_t>(v)] = static_cast<int64_t>(idx);
    }

    int64_t c_out(int64_t c) const {
        size_t ci = static_cast<size_t>(c);
        return (c_dir[ci] == 1) ? c_v2[ci] : c_v1[ci];
    }

    int64_t c_in(int64_t c) const {
        size_t ci = static_cast<size_t>(c);
        return (c_dir[ci] == 1) ? c_v1[ci] : c_v2[ci];
    }

    bool c_inputs_known(int64_t c, int64_t mark) const {
        size_t ci = static_cast<size_t>(c);
        int64_t k = c_kind[ci];
        if (k <= 1) return true;
        size_t inp = static_cast<size_t>(c_in(c));
        if (v_mark[inp] != mark && v_stay[inp] == 0 && v_det[inp] != -1) return false;
        if (k == 3) {
            size_t sc = static_cast<size_t>(c_scale[ci]);
            size_t of = static_cast<size_t>(c_off[ci]);
            if (v_mark[sc] != mark && v_stay[sc] == 0 && v_det[sc] != -1) return false;
            if (v_mark[of] != mark && v_stay[of] == 0 && v_det[of] != -1) return false;
        }
        return true;
    }

    void choose_method(int64_t c, int64_t mark) {
        size_t ci = static_cast<size_t>(c);
        int64_t k = c_kind[ci];
        if (k <= 1) {
            size_t v = static_cast<size_t>(c_v2[ci]);
            c_dir[ci] = (v_mark[v] != mark && c_str[ci] < v_walk[v]) ? 1 : 0;
            return;
        }
        size_t v1 = static_cast<size_t>(c_v1[ci]);
        size_t v2 = static_cast<size_t>(c_v2[ci]);
        if (v_mark[v1] == mark) {
            c_dir[ci] = (v_mark[v2] != mark && c_str[ci] < v_walk[v2]) ? 1 : 0;
            return;
        }
        if (v_mark[v2] == mark) {
            c_dir[ci] = (v_mark[v1] != mark && c_str[ci] < v_walk[v1]) ? 2 : 0;
            return;
        }
        if (v_walk[v1] < v_walk[v2]) c_dir[ci] = (c_str[ci] < v_walk[v1]) ? 2 : 0;
        else c_dir[ci] = (c_str[ci] < v_walk[v2]) ? 1 : 0;
    }

    void c_exec(int64_t c) {
        size_t ci = static_cast<size_t>(c);
        int64_t k = c_kind[ci];
        if (k == 2) {
            size_t v1 = static_cast<size_t>(c_v1[ci]);
            size_t v2 = static_cast<size_t>(c_v2[ci]);
            if (c_dir[ci] == 1) v_val[v2] = v_val[v1];
            else v_val[v1] = v_val[v2];
        } else if (k == 3) {
            int64_t s = v_val[static_cast<size_t>(c_scale[ci])];
            int64_t o = v_val[static_cast<size_t>(c_off[ci])];
            size_t v1 = static_cast<size_t>(c_v1[ci]);
            size_t v2 = static_cast<size_t>(c_v2[ci]);
            if (c_dir[ci] == 1) {
                v_val[v2] = v_val[v1] * s + o;
            } else {
                int64_t d = s ? s : 1;
                v_val[v1] = (v_val[v2] - o) / d;
            }
        }
    }

    void recalc(int64_t c) {
        size_t ci = static_cast<size_t>(c);
        int64_t k = c_kind[ci];
        size_t out_v = static_cast<size_t>(c_out(c));
        if (k <= 1) {
            v_walk[out_v] = c_str[ci];
            v_stay[out_v] = (k == 0) ? 1 : 0;
            if (v_stay[out_v] == 1) c_exec(c);
            return;
        }
        size_t inp_v = static_cast<size_t>(c_in(c));
        int64_t w = v_walk[inp_v];
        if (c_str[ci] > w) w = c_str[ci];
        v_walk[out_v] = w;
        int64_t st = v_stay[inp_v];
        if (k == 3 && (v_stay[static_cast<size_t>(c_scale[ci])] == 0 ||
                       v_stay[static_cast<size_t>(c_off[ci])] == 0)) {
            st = 0;
        }
        v_stay[out_v] = st;
        if (st == 1) c_exec(c);
    }

    void incremental_add(int64_t c_start) {
        int64_t mark = ++mark_gen;
        int64_t overridden = c_start;
        std::array<int64_t, 512> q{};
        while (overridden != -1) {
            int64_t c = overridden;
            overridden = -1;
            choose_method(c, mark);
            if (c_dir[static_cast<size_t>(c)] != 0) {
                int64_t out_v = c_out(c);
                v_mark[static_cast<size_t>(out_v)] = mark;
                overridden = v_det[static_cast<size_t>(out_v)];
                if (overridden != -1) {
                    c_dir[static_cast<size_t>(overridden)] = 0;
                    c_sat[static_cast<size_t>(overridden)] = 0;
                }
                v_det[static_cast<size_t>(out_v)] = c;
                c_sat[static_cast<size_t>(c)] = 1;
                int qlen = 1;
                q[0] = out_v;
                for (int qi = 0; qi < qlen; ++qi) {
                    int64_t v = q[static_cast<size_t>(qi)];
                    int64_t ai = v_c_head[static_cast<size_t>(v)];
                    while (ai != -1) {
                        int64_t dc = adj_c[static_cast<size_t>(ai)];
                        if (c_sat[static_cast<size_t>(dc)] == 1 && dc != v_det[static_cast<size_t>(v)]) {
                            recalc(dc);
                            q[static_cast<size_t>(qlen++)] = c_out(dc);
                        }
                        ai = adj_next[static_cast<size_t>(ai)];
                    }
                }
            }
        }
    }

    int64_t add_constraint(int64_t kind, int64_t str, int64_t v1, int64_t v2, int64_t sc, int64_t off) {
        size_t id = static_cast<size_t>(c_cnt++);
        c_kind[id] = kind;
        c_str[id] = str;
        c_dir[id] = 0;
        c_sat[id] = 0;
        c_v1[id] = v1;
        c_v2[id] = v2;
        c_scale[id] = sc;
        c_off[id] = off;
        if (kind >= 2) link_vc(v1, static_cast<int64_t>(id));
        link_vc(v2, static_cast<int64_t>(id));
        if (kind == 3) {
            link_vc(sc, static_cast<int64_t>(id));
            link_vc(off, static_cast<int64_t>(id));
        }
        incremental_add(static_cast<int64_t>(id));
        return static_cast<int64_t>(id);
    }

    int64_t make_plan_and_exec(int64_t src_c) {
        int64_t mark = ++mark_gen;
        std::array<int64_t, 512> todo{};
        int tlen = 1;
        todo[0] = src_c;
        int64_t executed = 0;
        for (int ti = 0; ti < tlen; ++ti) {
            int64_t c = todo[static_cast<size_t>(ti)];
            int64_t out_v = c_out(c);
            if (v_mark[static_cast<size_t>(out_v)] != mark && c_inputs_known(c, mark)) {
                c_exec(c);
                ++executed;
                v_mark[static_cast<size_t>(out_v)] = mark;
                int64_t ai = v_c_head[static_cast<size_t>(out_v)];
                while (ai != -1) {
                    int64_t dc = adj_c[static_cast<size_t>(ai)];
                    if (c_sat[static_cast<size_t>(dc)] == 1 && dc != v_det[static_cast<size_t>(out_v)]) {
                        todo[static_cast<size_t>(tlen++)] = dc;
                    }
                    ai = adj_next[static_cast<size_t>(ai)];
                }
            }
        }
        return executed;
    }
};

}  // namespace

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    auto db = std::make_unique<DBState>();
    auto db2 = std::make_unique<DBState>();
    int64_t total_exec = 0;
    int64_t ck = 0;

    for (int64_t rep = 0; rep < 120; ++rep) {
        db->init();
        constexpr int n = 100;
        std::array<int64_t, 101> vars{};
        for (int i = 0; i <= n; ++i) vars[static_cast<size_t>(i)] = db->add_var(0);
        for (int i = 0; i < n; ++i) {
            db->add_constraint(2, 0, vars[static_cast<size_t>(i)], vars[static_cast<size_t>(i + 1)], -1, -1);
        }
        db->add_constraint(0, 4, -1, vars[static_cast<size_t>(n)], -1, -1);
        int64_t edit_c = db->add_constraint(1, 1, -1, vars[0], -1, -1);
        for (int64_t i = 0; i < 100; ++i) {
            db->v_val[static_cast<size_t>(vars[0])] = i + rep;
            total_exec += db->make_plan_and_exec(edit_c);
            ck = (ck * 31 + db->v_val[static_cast<size_t>(vars[static_cast<size_t>(n)])]) % mod_v;
        }

        db2->init();
        int64_t scale_v = db2->add_var(10);
        int64_t off_v = db2->add_var(1000);
        int64_t dst = -1;
        int64_t src = -1;
        for (int64_t i = 0; i < n; ++i) {
            src = db2->add_var(i);
            dst = db2->add_var(i);
            db2->add_constraint(0, 4, -1, src, -1, -1);
            db2->add_constraint(3, 0, src, dst, scale_v, off_v);
        }
        int64_t edit_s = db2->add_constraint(1, 1, -1, scale_v, -1, -1);
        db2->v_val[static_cast<size_t>(scale_v)] = 5 + (rep % 7);
        total_exec += db2->make_plan_and_exec(edit_s);
        ck = (ck * 31 + db2->v_val[static_cast<size_t>(dst)]) % mod_v;

        int64_t edit_o = db2->add_constraint(1, 1, -1, off_v, -1, -1);
        db2->v_val[static_cast<size_t>(off_v)] = 2000 + rep;
        total_exec += db2->make_plan_and_exec(edit_o);
        ck = (ck * 31 + db2->v_val[static_cast<size_t>(dst)]) % mod_v;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_exec), static_cast<long long>(ck));
    return 0;
}
