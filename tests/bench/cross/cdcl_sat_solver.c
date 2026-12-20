#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int lit_var(int64_t lit) { return (int)(lit >> 1); }
static int64_t lit_neg(int64_t lit) { return lit ^ 1; }
static int64_t lit_val(const int64_t *assign, int64_t lit) {
    int64_t v = assign[lit >> 1];
    if (v == -1) return -1;
    return ((lit & 1) == 0) ? v : (1 - v);
}
static void link_watch(int *w_head, int *w_next, int slot, int64_t lit) {
    w_next[slot] = w_head[lit];
    w_head[lit] = slot;
}

static int64_t solve_cnf(int n_vars, const int64_t *orig_lits, const int *orig_off, const int *orig_len, int n_orig) {
    const int max_clauses = 8192, max_lits = 65536;
    int *c_off = (int *)malloc((size_t)max_clauses * sizeof(int));
    int *c_len = (int *)malloc((size_t)max_clauses * sizeof(int));
    int *c_w0 = (int *)malloc((size_t)max_clauses * sizeof(int));
    int *c_w1 = (int *)malloc((size_t)max_clauses * sizeof(int));
    int64_t *lits = (int64_t *)malloc((size_t)max_lits * sizeof(int64_t));
    int *w_head = (int *)malloc((size_t)(n_vars * 2) * sizeof(int));
    for (int i = 0; i < n_vars * 2; i++) w_head[i] = -1;
    int *w_next = (int *)malloc((size_t)(max_clauses * 2) * sizeof(int));
    for (int i = 0; i < max_clauses * 2; i++) w_next[i] = -1;

    int n_clauses = 0, lit_top = 0;
    for (int ci = 0; ci < n_orig; ci++) {
        int cl = orig_len[ci], co = orig_off[ci];
        c_off[ci] = lit_top; c_len[ci] = cl;
        for (int k = 0; k < cl; k++) lits[lit_top + k] = orig_lits[co + k];
        lit_top += cl;
        if (cl >= 2) {
            c_w0[ci] = 0; c_w1[ci] = 1;
            link_watch(w_head, w_next, ci * 2, lit_neg(lits[c_off[ci]]));
            link_watch(w_head, w_next, ci * 2 + 1, lit_neg(lits[c_off[ci] + 1]));
        }
        n_clauses++;
    }

    int64_t assign[64], act[64], trail[64], learnt[68];
    int level[64], reason[64], seen[64], trail_lim[64];
    for (int i = 0; i < n_vars; i++) { assign[i] = -1; level[i] = 0; reason[i] = -1; act[i] = 0; seen[i] = 0; }
    for (int i = 0; i < lit_top; i++) act[lit_var(lits[i])]++;

    int trail_sz = 0, qhead = 0, cur_lvl = 0;
    int64_t conflicts = 0, act_inc = 16, ret = 0;

    for (int ci = 0; ci < n_orig; ci++) {
        if (c_len[ci] == 1) {
            int64_t lit = lits[c_off[ci]];
            int v = lit_var(lit);
            int64_t want = 1 - (lit & 1);
            if (assign[v] == -1) { assign[v] = want; level[v] = 0; reason[v] = ci; trail[trail_sz++] = lit; }
            else if (assign[v] != want) { ret = -(conflicts + 1); goto cleanup; }
        }
    }

    for (;;) {
        int confl = -1;
        while (qhead < trail_sz && confl == -1) {
            int64_t p_lit = trail[qhead++];
            int slot = w_head[p_lit];
            w_head[p_lit] = -1;
            while (slot != -1) {
                int nxt_slot = w_next[slot];
                int c = slot >> 1, which = slot & 1, off = c_off[c], cl = c_len[c];
                int i0 = c_w0[c], i1 = c_w1[c];
                int other_idx = (which == 0) ? i1 : i0;
                int false_idx = (which == 0) ? i0 : i1;
                int64_t first = lits[off + other_idx];
                if (lit_val(assign, first) == 1) {
                    link_watch(w_head, w_next, slot, p_lit);
                } else {
                    int found = -1;
                    for (int k = 0; k < cl; k++) {
                        if (k != other_idx && k != false_idx && lit_val(assign, lits[off + k]) != 0) { found = k; break; }
                    }
                    if (found != -1) {
                        if (which == 0) c_w0[c] = found; else c_w1[c] = found;
                        link_watch(w_head, w_next, slot, lit_neg(lits[off + found]));
                    } else {
                        link_watch(w_head, w_next, slot, p_lit);
                        if (lit_val(assign, first) == 0) {
                            confl = c;
                            int rem = nxt_slot;
                            while (rem != -1) { int rn = w_next[rem]; link_watch(w_head, w_next, rem, p_lit); rem = rn; }
                            break;
                        } else {
                            int v = lit_var(first);
                            assign[v] = 1 - (first & 1); level[v] = cur_lvl; reason[v] = c; trail[trail_sz++] = first;
                        }
                    }
                }
                slot = nxt_slot;
            }
        }
        if (confl != -1) {
            conflicts++;
            if (cur_lvl == 0) { ret = -(conflicts + 1); goto cleanup; }
            for (int i = 0; i < n_vars; i++) seen[i] = 0;
            int l_len = 1, counter = 0, c_cur = confl, ti = trail_sz - 1;
            int64_t p_lit = -1;
            for (;;) {
                int off = c_off[c_cur], cl = c_len[c_cur];
                for (int k = 0; k < cl; k++) {
                    int64_t ql = lits[off + k];
                    int qv = lit_var(ql);
                    if (seen[qv] == 0 && level[qv] > 0 && (p_lit == -1 || qv != lit_var(p_lit))) {
                        seen[qv] = 1; act[qv] += act_inc;
                        if (level[qv] == cur_lvl) counter++; else learnt[l_len++] = ql;
                    }
                }
                while (seen[lit_var(trail[ti])] == 0) ti--;
                p_lit = trail[ti--];
                int pv = lit_var(p_lit);
                seen[pv] = 0; counter--;
                if (counter <= 0) break;
                c_cur = reason[pv];
            }
            learnt[0] = lit_neg(p_lit);
            int bt_lvl = 0, bt_idx = 1;
            if (l_len > 1) {
                for (int k = 1; k < l_len; k++) {
                    int lv = level[lit_var(learnt[k])];
                    if (lv > bt_lvl) { bt_lvl = lv; bt_idx = k; }
                }
                int64_t tmp = learnt[1]; learnt[1] = learnt[bt_idx]; learnt[bt_idx] = tmp;
            }
            while (trail_sz > trail_lim[bt_lvl]) {
                int tv = lit_var(trail[--trail_sz]);
                assign[tv] = -1; reason[tv] = -1;
            }
            cur_lvl = bt_lvl; qhead = trail_sz;
            int nc = -1;
            if (n_clauses < max_clauses && lit_top + l_len <= max_lits) {
                nc = n_clauses++;
                c_off[nc] = lit_top; c_len[nc] = l_len;
                for (int k = 0; k < l_len; k++) lits[lit_top + k] = learnt[k];
                lit_top += l_len;
                if (l_len >= 2) {
                    c_w0[nc] = 0; c_w1[nc] = 1;
                    link_watch(w_head, w_next, nc * 2, lit_neg(lits[c_off[nc]]));
                    link_watch(w_head, w_next, nc * 2 + 1, lit_neg(lits[c_off[nc] + 1]));
                }
            }
            int64_t a_lit = learnt[0];
            int av = lit_var(a_lit);
            assign[av] = 1 - (a_lit & 1); level[av] = cur_lvl; reason[av] = nc; trail[trail_sz++] = a_lit;
            act_inc += 2;
            if (act_inc > 4096) { for (int i = 0; i < n_vars; i++) act[i] >>= 2; act_inc >>= 2; }
        } else {
            int best_v = -1; int64_t best_a = -1;
            for (int i = 0; i < n_vars; i++) if (assign[i] == -1 && act[i] > best_a) { best_a = act[i]; best_v = i; }
            if (best_v == -1) {
                for (int ci = 0; ci < n_orig; ci++) {
                    int co = orig_off[ci], cl = orig_len[ci], sat_c = 0;
                    for (int k = 0; k < cl; k++) if (lit_val(assign, orig_lits[co + k]) == 1) { sat_c = 1; break; }
                    if (!sat_c) { ret = -999999; goto cleanup; }
                }
                int64_t m_hash = 0;
                for (int i = 0; i < n_vars; i++) m_hash = (m_hash * 3 + assign[i] + 1) & 65535;
                ret = conflicts * 65536 + m_hash;
                goto cleanup;
            }
            trail_lim[cur_lvl++] = trail_sz;
            int64_t d_lit = (int64_t)best_v * 2 + (best_v & 1);
            assign[best_v] = 1 - (d_lit & 1); level[best_v] = cur_lvl; reason[best_v] = -1; trail[trail_sz++] = d_lit;
        }
    }
cleanup:
    free(c_off); free(c_len); free(c_w0); free(c_w1); free(lits); free(w_head); free(w_next);
    return ret;
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    int64_t orig_lits[4096];
    int orig_off[1024], orig_len[1024];
    int64_t rng = 42424242LL, sat_count = 0, ck = 0;
    for (int inst = 0; inst < 480; inst++) {
        int n_vars = 0, n_cl = 0, lpos = 0;
        if ((inst % 3) == 0) {
            const int nv = 12; n_vars = nv * 3;
            for (int v = 0; v < nv; v++) {
                orig_off[n_cl] = lpos; orig_len[n_cl] = 3;
                orig_lits[lpos] = (v * 3) * 2; orig_lits[lpos + 1] = (v * 3 + 1) * 2; orig_lits[lpos + 2] = (v * 3 + 2) * 2;
                lpos += 3; n_cl++;
            }
            int n_edges = 30 + (inst % 14);
            for (int e = 0; e < n_edges; e++) {
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL; int u = (int)(rng % nv);
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL; int w = (int)(rng % nv);
                if (w == u) w = (w + 1) % nv;
                for (int c = 0; c < 3; c++) {
                    orig_off[n_cl] = lpos; orig_len[n_cl] = 2;
                    orig_lits[lpos] = (u * 3 + c) * 2 + 1; orig_lits[lpos + 1] = (w * 3 + c) * 2 + 1;
                    lpos += 2; n_cl++;
                }
            }
        } else {
            n_vars = 40;
            int m_cl = 172 + (inst % 25);
            for (int ci = 0; ci < m_cl; ci++) {
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL; int v0 = (int)(rng % n_vars);
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL; int v1 = (int)(rng % n_vars);
                if (v1 == v0) v1 = (v1 + 1) % n_vars;
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL; int v2 = (int)(rng % n_vars);
                while (v2 == v0 || v2 == v1) v2 = (v2 + 1) % n_vars;
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                int s0 = (int)((rng >> 4) & 1), s1 = (int)((rng >> 5) & 1), s2 = (int)((rng >> 6) & 1);
                orig_off[n_cl] = lpos; orig_len[n_cl] = 3;
                orig_lits[lpos] = v0 * 2 + s0; orig_lits[lpos + 1] = v1 * 2 + s1; orig_lits[lpos + 2] = v2 * 2 + s2;
                lpos += 3; n_cl++;
            }
        }
        int64_t res = solve_cnf(n_vars, orig_lits, orig_off, orig_len, n_cl);
        if (res == -999999) return 1;
        if (res >= 0) { sat_count++; ck = (ck * 31 + res) % mod_v; } else { ck = (ck * 31 - res) % mod_v; }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", sat_count, ck);
    return 0;
}
