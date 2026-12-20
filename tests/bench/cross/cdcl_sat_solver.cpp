#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>
#include <vector>

namespace {

int lit_var(int64_t lit) {
    return static_cast<int>(lit >> 1);
}

int64_t lit_neg(int64_t lit) {
    return lit ^ 1;
}

int64_t lit_val(const std::array<int64_t, 64>& assign, int64_t lit) {
    int64_t v = assign[static_cast<size_t>(lit >> 1)];
    if (v == -1) return -1;
    return ((lit & 1) == 0) ? v : (1 - v);
}

void link_watch(std::vector<int>& w_head, std::vector<int>& w_next, int slot, int64_t lit) {
    size_t l = static_cast<size_t>(lit);
    w_next[static_cast<size_t>(slot)] = w_head[l];
    w_head[l] = slot;
}

int64_t solve_cnf(int n_vars, const std::array<int64_t, 4096>& orig_lits,
                  const std::array<int, 1024>& orig_off,
                  const std::array<int, 1024>& orig_len, int n_orig) {
    constexpr int max_clauses = 8192;
    constexpr int max_lits = 65536;

    std::vector<int> c_off(static_cast<size_t>(max_clauses));
    std::vector<int> c_len(static_cast<size_t>(max_clauses));
    std::vector<int> c_w0(static_cast<size_t>(max_clauses));
    std::vector<int> c_w1(static_cast<size_t>(max_clauses));
    std::vector<int64_t> lits(static_cast<size_t>(max_lits));
    std::vector<int> w_head(static_cast<size_t>(n_vars * 2), -1);
    std::vector<int> w_next(static_cast<size_t>(max_clauses * 2), -1);

    int n_clauses = 0;
    int lit_top = 0;
    for (int ci = 0; ci < n_orig; ++ci) {
        size_t uci = static_cast<size_t>(ci);
        int cl = orig_len[uci];
        int co = orig_off[uci];
        c_off[uci] = lit_top;
        c_len[uci] = cl;
        for (int k = 0; k < cl; ++k) {
            lits[static_cast<size_t>(lit_top + k)] = orig_lits[static_cast<size_t>(co + k)];
        }
        lit_top += cl;
        if (cl >= 2) {
            c_w0[uci] = 0;
            c_w1[uci] = 1;
            link_watch(w_head, w_next, ci * 2, lit_neg(lits[static_cast<size_t>(c_off[uci])]));
            link_watch(w_head, w_next, ci * 2 + 1, lit_neg(lits[static_cast<size_t>(c_off[uci] + 1)]));
        }
        ++n_clauses;
    }

    std::array<int64_t, 64> assign{};
    std::array<int64_t, 64> act{};
    std::array<int64_t, 64> trail{};
    std::array<int64_t, 68> learnt{};
    std::array<int, 64> level{};
    std::array<int, 64> reason{};
    std::array<int, 64> seen{};
    std::array<int, 64> trail_lim{};

    assign.fill(-1);
    level.fill(0);
    reason.fill(-1);
    act.fill(0);
    seen.fill(0);

    for (int i = 0; i < lit_top; ++i) {
        ++act[static_cast<size_t>(lit_var(lits[static_cast<size_t>(i)]))];
    }

    int trail_sz = 0;
    int qhead = 0;
    int cur_lvl = 0;
    int64_t conflicts = 0;
    int64_t act_inc = 16;

    for (int ci = 0; ci < n_orig; ++ci) {
        size_t uci = static_cast<size_t>(ci);
        if (c_len[uci] == 1) {
            int64_t lit = lits[static_cast<size_t>(c_off[uci])];
            size_t v = static_cast<size_t>(lit_var(lit));
            int64_t want = 1 - (lit & 1);
            if (assign[v] == -1) {
                assign[v] = want;
                level[v] = 0;
                reason[v] = ci;
                trail[static_cast<size_t>(trail_sz++)] = lit;
            } else if (assign[v] != want) {
                return -(conflicts + 1);
            }
        }
    }

    for (;;) {
        int confl = -1;
        while (qhead < trail_sz && confl == -1) {
            int64_t p_lit = trail[static_cast<size_t>(qhead++)];
            int slot = w_head[static_cast<size_t>(p_lit)];
            w_head[static_cast<size_t>(p_lit)] = -1;
            while (slot != -1) {
                int nxt_slot = w_next[static_cast<size_t>(slot)];
                int c = slot >> 1;
                size_t uc = static_cast<size_t>(c);
                int which = slot & 1;
                int off = c_off[uc];
                int cl = c_len[uc];
                int i0 = c_w0[uc];
                int i1 = c_w1[uc];
                int other_idx = (which == 0) ? i1 : i0;
                int false_idx = (which == 0) ? i0 : i1;
                int64_t first = lits[static_cast<size_t>(off + other_idx)];
                if (lit_val(assign, first) == 1) {
                    link_watch(w_head, w_next, slot, p_lit);
                } else {
                    int found = -1;
                    for (int k = 0; k < cl; ++k) {
                        if (k != other_idx && k != false_idx &&
                            lit_val(assign, lits[static_cast<size_t>(off + k)]) != 0) {
                            found = k;
                            break;
                        }
                    }
                    if (found != -1) {
                        if (which == 0) c_w0[uc] = found;
                        else c_w1[uc] = found;
                        link_watch(w_head, w_next, slot, lit_neg(lits[static_cast<size_t>(off + found)]));
                    } else {
                        link_watch(w_head, w_next, slot, p_lit);
                        if (lit_val(assign, first) == 0) {
                            confl = c;
                            int rem = nxt_slot;
                            while (rem != -1) {
                                int rn = w_next[static_cast<size_t>(rem)];
                                link_watch(w_head, w_next, rem, p_lit);
                                rem = rn;
                            }
                            break;
                        } else {
                            size_t v = static_cast<size_t>(lit_var(first));
                            assign[v] = 1 - (first & 1);
                            level[v] = cur_lvl;
                            reason[v] = c;
                            trail[static_cast<size_t>(trail_sz++)] = first;
                        }
                    }
                }
                slot = nxt_slot;
            }
        }
        if (confl != -1) {
            ++conflicts;
            if (cur_lvl == 0) return -(conflicts + 1);
            for (int i = 0; i < n_vars; ++i) seen[static_cast<size_t>(i)] = 0;
            int l_len = 1;
            int counter = 0;
            int c_cur = confl;
            int ti = trail_sz - 1;
            int64_t p_lit = -1;
            for (;;) {
                size_t uc_cur = static_cast<size_t>(c_cur);
                int off = c_off[uc_cur];
                int cl = c_len[uc_cur];
                for (int k = 0; k < cl; ++k) {
                    int64_t ql = lits[static_cast<size_t>(off + k)];
                    size_t qv = static_cast<size_t>(lit_var(ql));
                    if (seen[qv] == 0 && level[qv] > 0 &&
                        (p_lit == -1 || static_cast<int>(qv) != lit_var(p_lit))) {
                        seen[qv] = 1;
                        act[qv] += act_inc;
                        if (level[qv] == cur_lvl) ++counter;
                        else learnt[static_cast<size_t>(l_len++)] = ql;
                    }
                }
                while (seen[static_cast<size_t>(lit_var(trail[static_cast<size_t>(ti)]))] == 0) --ti;
                p_lit = trail[static_cast<size_t>(ti--)];
                size_t pv = static_cast<size_t>(lit_var(p_lit));
                seen[pv] = 0;
                --counter;
                if (counter <= 0) break;
                c_cur = reason[pv];
            }
            learnt[0] = lit_neg(p_lit);
            int bt_lvl = 0;
            int bt_idx = 1;
            if (l_len > 1) {
                for (int k = 1; k < l_len; ++k) {
                    int lv = level[static_cast<size_t>(lit_var(learnt[static_cast<size_t>(k)]))];
                    if (lv > bt_lvl) {
                        bt_lvl = lv;
                        bt_idx = k;
                    }
                }
                std::swap(learnt[1], learnt[static_cast<size_t>(bt_idx)]);
            }
            while (trail_sz > trail_lim[static_cast<size_t>(bt_lvl)]) {
                size_t tv = static_cast<size_t>(lit_var(trail[static_cast<size_t>(--trail_sz)]));
                assign[tv] = -1;
                reason[tv] = -1;
            }
            cur_lvl = bt_lvl;
            qhead = trail_sz;
            int nc = -1;
            if (n_clauses < max_clauses && lit_top + l_len <= max_lits) {
                nc = n_clauses++;
                size_t unc = static_cast<size_t>(nc);
                c_off[unc] = lit_top;
                c_len[unc] = l_len;
                for (int k = 0; k < l_len; ++k) {
                    lits[static_cast<size_t>(lit_top + k)] = learnt[static_cast<size_t>(k)];
                }
                lit_top += l_len;
                if (l_len >= 2) {
                    c_w0[unc] = 0;
                    c_w1[unc] = 1;
                    link_watch(w_head, w_next, nc * 2, lit_neg(lits[static_cast<size_t>(c_off[unc])]));
                    link_watch(w_head, w_next, nc * 2 + 1, lit_neg(lits[static_cast<size_t>(c_off[unc] + 1)]));
                }
            }
            int64_t a_lit = learnt[0];
            size_t av = static_cast<size_t>(lit_var(a_lit));
            assign[av] = 1 - (a_lit & 1);
            level[av] = cur_lvl;
            reason[av] = nc;
            trail[static_cast<size_t>(trail_sz++)] = a_lit;
            act_inc += 2;
            if (act_inc > 4096) {
                for (int i = 0; i < n_vars; ++i) act[static_cast<size_t>(i)] >>= 2;
                act_inc >>= 2;
            }
        } else {
            int best_v = -1;
            int64_t best_a = -1;
            for (int i = 0; i < n_vars; ++i) {
                size_t ui = static_cast<size_t>(i);
                if (assign[ui] == -1 && act[ui] > best_a) {
                    best_a = act[ui];
                    best_v = i;
                }
            }
            if (best_v == -1) {
                for (int ci = 0; ci < n_orig; ++ci) {
                    size_t uci = static_cast<size_t>(ci);
                    int co = orig_off[uci];
                    int cl = orig_len[uci];
                    bool sat_c = false;
                    for (int k = 0; k < cl; ++k) {
                        if (lit_val(assign, orig_lits[static_cast<size_t>(co + k)]) == 1) {
                            sat_c = true;
                            break;
                        }
                    }
                    if (!sat_c) return -999999;
                }
                int64_t m_hash = 0;
                for (int i = 0; i < n_vars; ++i) {
                    m_hash = (m_hash * 3 + assign[static_cast<size_t>(i)] + 1) & 65535;
                }
                return conflicts * 65536 + m_hash;
            }
            trail_lim[static_cast<size_t>(cur_lvl++)] = trail_sz;
            int64_t d_lit = static_cast<int64_t>(best_v) * 2 + (best_v & 1);
            size_t ubv = static_cast<size_t>(best_v);
            assign[ubv] = 1 - (d_lit & 1);
            level[ubv] = cur_lvl;
            reason[ubv] = -1;
            trail[static_cast<size_t>(trail_sz++)] = d_lit;
        }
    }
}

}  // namespace

int main() {
    constexpr int64_t mod_v = 1000000007LL;
    std::array<int64_t, 4096> orig_lits{};
    std::array<int, 1024> orig_off{};
    std::array<int, 1024> orig_len{};

    uint64_t rng = 42424242ULL;
    int64_t sat_count = 0;
    int64_t ck = 0;

    for (int inst = 0; inst < 480; ++inst) {
        int n_vars = 0;
        int n_cl = 0;
        int lpos = 0;
        if ((inst % 3) == 0) {
            constexpr int nv = 12;
            n_vars = nv * 3;
            for (int v = 0; v < nv; ++v) {
                orig_off[static_cast<size_t>(n_cl)] = lpos;
                orig_len[static_cast<size_t>(n_cl)] = 3;
                orig_lits[static_cast<size_t>(lpos)] = (v * 3) * 2;
                orig_lits[static_cast<size_t>(lpos + 1)] = (v * 3 + 1) * 2;
                orig_lits[static_cast<size_t>(lpos + 2)] = (v * 3 + 2) * 2;
                lpos += 3;
                ++n_cl;
            }
            int n_edges = 30 + (inst % 14);
            for (int e = 0; e < n_edges; ++e) {
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int u = static_cast<int>(rng % static_cast<uint64_t>(nv));
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int w = static_cast<int>(rng % static_cast<uint64_t>(nv));
                if (w == u) w = (w + 1) % nv;
                for (int c = 0; c < 3; ++c) {
                    orig_off[static_cast<size_t>(n_cl)] = lpos;
                    orig_len[static_cast<size_t>(n_cl)] = 2;
                    orig_lits[static_cast<size_t>(lpos)] = (u * 3 + c) * 2 + 1;
                    orig_lits[static_cast<size_t>(lpos + 1)] = (w * 3 + c) * 2 + 1;
                    lpos += 2;
                    ++n_cl;
                }
            }
        } else {
            n_vars = 40;
            int m_cl = 172 + (inst % 25);
            for (int ci = 0; ci < m_cl; ++ci) {
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int v0 = static_cast<int>(rng % static_cast<uint64_t>(n_vars));
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int v1 = static_cast<int>(rng % static_cast<uint64_t>(n_vars));
                if (v1 == v0) v1 = (v1 + 1) % n_vars;
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int v2 = static_cast<int>(rng % static_cast<uint64_t>(n_vars));
                while (v2 == v0 || v2 == v1) v2 = (v2 + 1) % n_vars;
                rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
                int s0 = static_cast<int>((rng >> 4) & 1ULL);
                int s1 = static_cast<int>((rng >> 5) & 1ULL);
                int s2 = static_cast<int>((rng >> 6) & 1ULL);
                orig_off[static_cast<size_t>(n_cl)] = lpos;
                orig_len[static_cast<size_t>(n_cl)] = 3;
                orig_lits[static_cast<size_t>(lpos)] = v0 * 2 + s0;
                orig_lits[static_cast<size_t>(lpos + 1)] = v1 * 2 + s1;
                orig_lits[static_cast<size_t>(lpos + 2)] = v2 * 2 + s2;
                lpos += 3;
                ++n_cl;
            }
        }
        int64_t res = solve_cnf(n_vars, orig_lits, orig_off, orig_len, n_cl);
        if (res == -999999) return 1;
        if (res >= 0) {
            ++sat_count;
            ck = (ck * 31 + res) % mod_v;
        } else {
            ck = (ck * 31 - res) % mod_v;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(sat_count), static_cast<long long>(ck));
    return 0;
}
