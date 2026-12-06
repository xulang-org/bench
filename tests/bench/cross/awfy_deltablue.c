#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_V 512
#define MAX_C 1024
#define MAX_ADJ 2048

typedef struct {
    int64_t v_val[MAX_V], v_det[MAX_V], v_mark[MAX_V], v_walk[MAX_V], v_stay[MAX_V], v_c_head[MAX_V];
    int v_cnt;
    int64_t c_kind[MAX_C], c_str[MAX_C], c_dir[MAX_C], c_sat[MAX_C], c_v1[MAX_C], c_v2[MAX_C], c_scale[MAX_C], c_off[MAX_C];
    int c_cnt;
    int64_t adj_c[MAX_ADJ], adj_next[MAX_ADJ];
    int adj_cnt;
    int64_t mark_gen;
} DBState;

static void init_db(DBState *db) {
    db->v_cnt = 0; db->c_cnt = 0; db->adj_cnt = 0; db->mark_gen = 0;
    for (int i = 0; i < MAX_V; i++) { db->v_val[i] = 0; db->v_det[i] = -1; db->v_mark[i] = 0; db->v_walk[i] = 6; db->v_stay[i] = 1; db->v_c_head[i] = -1; }
    for (int i = 0; i < MAX_C; i++) { db->c_kind[i] = db->c_str[i] = db->c_dir[i] = db->c_sat[i] = 0; db->c_v1[i] = db->c_v2[i] = db->c_scale[i] = db->c_off[i] = -1; }
    for (int i = 0; i < MAX_ADJ; i++) { db->adj_c[i] = -1; db->adj_next[i] = -1; }
}
static int64_t add_var(DBState *db, int64_t val) {
    int id = db->v_cnt++;
    db->v_val[id] = val; db->v_det[id] = -1; db->v_mark[id] = 0; db->v_walk[id] = 6; db->v_stay[id] = 1; db->v_c_head[id] = -1;
    return id;
}
static void link_vc(DBState *db, int64_t v, int64_t c) {
    int idx = db->adj_cnt++;
    db->adj_c[idx] = c; db->adj_next[idx] = db->v_c_head[v]; db->v_c_head[v] = idx;
}
static int64_t c_out(const DBState *db, int64_t c) { return (db->c_dir[c] == 1) ? db->c_v2[c] : db->c_v1[c]; }
static int64_t c_in(const DBState *db, int64_t c) { return (db->c_dir[c] == 1) ? db->c_v1[c] : db->c_v2[c]; }

static int c_inputs_known(const DBState *db, int64_t c, int64_t mark) {
    int64_t k = db->c_kind[c];
    if (k <= 1) return 1;
    int64_t inp = c_in(db, c);
    if (db->v_mark[inp] != mark && db->v_stay[inp] == 0 && db->v_det[inp] != -1) return 0;
    if (k == 3) {
        int64_t sc = db->c_scale[c], of = db->c_off[c];
        if (db->v_mark[sc] != mark && db->v_stay[sc] == 0 && db->v_det[sc] != -1) return 0;
        if (db->v_mark[of] != mark && db->v_stay[of] == 0 && db->v_det[of] != -1) return 0;
    }
    return 1;
}
static void choose_method(DBState *db, int64_t c, int64_t mark) {
    int64_t k = db->c_kind[c];
    if (k <= 1) {
        int64_t v = db->c_v2[c];
        db->c_dir[c] = (db->v_mark[v] != mark && db->c_str[c] < db->v_walk[v]) ? 1 : 0;
        return;
    }
    int64_t v1 = db->c_v1[c], v2 = db->c_v2[c];
    if (db->v_mark[v1] == mark) { db->c_dir[c] = (db->v_mark[v2] != mark && db->c_str[c] < db->v_walk[v2]) ? 1 : 0; return; }
    if (db->v_mark[v2] == mark) { db->c_dir[c] = (db->v_mark[v1] != mark && db->c_str[c] < db->v_walk[v1]) ? 2 : 0; return; }
    if (db->v_walk[v1] < db->v_walk[v2]) db->c_dir[c] = (db->c_str[c] < db->v_walk[v1]) ? 2 : 0;
    else db->c_dir[c] = (db->c_str[c] < db->v_walk[v2]) ? 1 : 0;
}
static void c_exec(DBState *db, int64_t c) {
    int64_t k = db->c_kind[c];
    if (k == 2) {
        if (db->c_dir[c] == 1) db->v_val[db->c_v2[c]] = db->v_val[db->c_v1[c]];
        else db->v_val[db->c_v1[c]] = db->v_val[db->c_v2[c]];
    } else if (k == 3) {
        int64_t s = db->v_val[db->c_scale[c]], o = db->v_val[db->c_off[c]];
        if (db->c_dir[c] == 1) db->v_val[db->c_v2[c]] = db->v_val[db->c_v1[c]] * s + o;
        else { int64_t d = s ? s : 1; db->v_val[db->c_v1[c]] = (db->v_val[db->c_v2[c]] - o) / d; }
    }
}
static void recalc(DBState *db, int64_t c) {
    int64_t k = db->c_kind[c], out_v = c_out(db, c);
    if (k <= 1) {
        db->v_walk[out_v] = db->c_str[c];
        db->v_stay[out_v] = (k == 0) ? 1 : 0;
        if (db->v_stay[out_v] == 1) c_exec(db, c);
        return;
    }
    int64_t inp_v = c_in(db, c), w = db->v_walk[inp_v];
    if (db->c_str[c] > w) w = db->c_str[c];
    db->v_walk[out_v] = w;
    int64_t st = db->v_stay[inp_v];
    if (k == 3 && (db->v_stay[db->c_scale[c]] == 0 || db->v_stay[db->c_off[c]] == 0)) st = 0;
    db->v_stay[out_v] = st;
    if (st == 1) c_exec(db, c);
}
static void incremental_add(DBState *db, int64_t c_start) {
    int64_t mark = ++db->mark_gen, overridden = c_start, q[512];
    while (overridden != -1) {
        int64_t c = overridden; overridden = -1;
        choose_method(db, c, mark);
        if (db->c_dir[c] != 0) {
            int64_t out_v = c_out(db, c);
            db->v_mark[out_v] = mark;
            overridden = db->v_det[out_v];
            if (overridden != -1) { db->c_dir[overridden] = 0; db->c_sat[overridden] = 0; }
            db->v_det[out_v] = c; db->c_sat[c] = 1;
            int qlen = 1; q[0] = out_v;
            for (int qi = 0; qi < qlen; qi++) {
                int64_t v = q[qi], ai = db->v_c_head[v];
                while (ai != -1) {
                    int64_t dc = db->adj_c[ai];
                    if (db->c_sat[dc] == 1 && dc != db->v_det[v]) { recalc(db, dc); q[qlen++] = c_out(db, dc); }
                    ai = db->adj_next[ai];
                }
            }
        }
    }
}
static int64_t add_constraint(DBState *db, int64_t kind, int64_t str, int64_t v1, int64_t v2, int64_t sc, int64_t off) {
    int id = db->c_cnt++;
    db->c_kind[id] = kind; db->c_str[id] = str; db->c_dir[id] = 0; db->c_sat[id] = 0;
    db->c_v1[id] = v1; db->c_v2[id] = v2; db->c_scale[id] = sc; db->c_off[id] = off;
    if (kind >= 2) link_vc(db, v1, id);
    link_vc(db, v2, id);
    if (kind == 3) { link_vc(db, sc, id); link_vc(db, off, id); }
    incremental_add(db, id);
    return id;
}
static int64_t make_plan_and_exec(DBState *db, int64_t src_c) {
    int64_t mark = ++db->mark_gen, todo[512];
    int tlen = 1; todo[0] = src_c;
    int64_t executed = 0;
    for (int ti = 0; ti < tlen; ti++) {
        int64_t c = todo[ti], out_v = c_out(db, c);
        if (db->v_mark[out_v] != mark && c_inputs_known(db, c, mark)) {
            c_exec(db, c); executed++; db->v_mark[out_v] = mark;
            int64_t ai = db->v_c_head[out_v];
            while (ai != -1) {
                int64_t dc = db->adj_c[ai];
                if (db->c_sat[dc] == 1 && dc != db->v_det[out_v]) todo[tlen++] = dc;
                ai = db->adj_next[ai];
            }
        }
    }
    return executed;
}

int main(void) {
    const int64_t mod_v = 1000000007LL;
    DBState *db = (DBState *)malloc(sizeof(DBState));
    DBState *db2 = (DBState *)malloc(sizeof(DBState));
    int64_t total_exec = 0, ck = 0;
    for (int64_t rep = 0; rep < 120; rep++) {
        init_db(db);
        const int n = 100;
        int64_t vars[101];
        for (int i = 0; i <= n; i++) vars[i] = add_var(db, 0);
        for (int i = 0; i < n; i++) add_constraint(db, 2, 0, vars[i], vars[i + 1], -1, -1);
        add_constraint(db, 0, 4, -1, vars[n], -1, -1);
        int64_t edit_c = add_constraint(db, 1, 1, -1, vars[0], -1, -1);
        for (int64_t i = 0; i < 100; i++) {
            db->v_val[vars[0]] = i + rep;
            total_exec += make_plan_and_exec(db, edit_c);
            ck = (ck * 31 + db->v_val[vars[n]]) % mod_v;
        }

        init_db(db2);
        int64_t scale_v = add_var(db2, 10), off_v = add_var(db2, 1000), dst = -1, src = -1;
        for (int64_t i = 0; i < n; i++) {
            src = add_var(db2, i); dst = add_var(db2, i);
            add_constraint(db2, 0, 4, -1, src, -1, -1);
            add_constraint(db2, 3, 0, src, dst, scale_v, off_v);
        }
        int64_t edit_s = add_constraint(db2, 1, 1, -1, scale_v, -1, -1);
        db2->v_val[scale_v] = 5 + (rep % 7);
        total_exec += make_plan_and_exec(db2, edit_s);
        ck = (ck * 31 + db2->v_val[dst]) % mod_v;

        int64_t edit_o = add_constraint(db2, 1, 1, -1, off_v, -1, -1);
        db2->v_val[off_v] = 2000 + rep;
        total_exec += make_plan_and_exec(db2, edit_o);
        ck = (ck * 31 + db2->v_val[dst]) % mod_v;
    }
    free(db); free(db2);
    printf("%" PRId64 "\n%" PRId64 "\n", total_exec, ck);
    return 0;
}
