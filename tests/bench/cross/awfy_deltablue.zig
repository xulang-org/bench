const std = @import("std");

const MAX_V = 512;
const MAX_C = 1024;
const MAX_ADJ = 2048;

const DBState = struct {
    v_val: [MAX_V]i64 = @splat(0),
    v_det: [MAX_V]i64 = @splat(-1),
    v_mark: [MAX_V]i64 = @splat(0),
    v_walk: [MAX_V]i64 = @splat(6),
    v_stay: [MAX_V]i64 = @splat(1),
    v_c_head: [MAX_V]i64 = @splat(-1),
    v_cnt: usize = 0,
    c_kind: [MAX_C]i64 = @splat(0),
    c_str: [MAX_C]i64 = @splat(0),
    c_dir: [MAX_C]i64 = @splat(0),
    c_sat: [MAX_C]i64 = @splat(0),
    c_v1: [MAX_C]i64 = @splat(-1),
    c_v2: [MAX_C]i64 = @splat(-1),
    c_scale: [MAX_C]i64 = @splat(-1),
    c_off: [MAX_C]i64 = @splat(-1),
    c_cnt: usize = 0,
    adj_c: [MAX_ADJ]i64 = @splat(-1),
    adj_next: [MAX_ADJ]i64 = @splat(-1),
    adj_cnt: usize = 0,
    mark_gen: i64 = 0,
};

fn initDb(db: *DBState) void {
    db.v_cnt = 0;
    db.c_cnt = 0;
    db.adj_cnt = 0;
    db.mark_gen = 0;
    @memset(&db.v_val, 0);
    @memset(&db.v_det, -1);
    @memset(&db.v_mark, 0);
    @memset(&db.v_walk, 6);
    @memset(&db.v_stay, 1);
    @memset(&db.v_c_head, -1);
    @memset(&db.c_kind, 0);
    @memset(&db.c_str, 0);
    @memset(&db.c_dir, 0);
    @memset(&db.c_sat, 0);
    @memset(&db.c_v1, -1);
    @memset(&db.c_v2, -1);
    @memset(&db.c_scale, -1);
    @memset(&db.c_off, -1);
    @memset(&db.adj_c, -1);
    @memset(&db.adj_next, -1);
}

fn addVar(db: *DBState, val: i64) i64 {
    const id = db.v_cnt;
    db.v_cnt += 1;
    db.v_val[id] = val;
    db.v_det[id] = -1;
    db.v_mark[id] = 0;
    db.v_walk[id] = 6;
    db.v_stay[id] = 1;
    db.v_c_head[id] = -1;
    return @intCast(id);
}

fn linkVc(db: *DBState, v: i64, c: i64) void {
    const idx = db.adj_cnt;
    db.adj_cnt += 1;
    const vu: usize = @intCast(v);
    db.adj_c[idx] = c;
    db.adj_next[idx] = db.v_c_head[vu];
    db.v_c_head[vu] = @intCast(idx);
}

inline fn cOut(db: *const DBState, c: usize) i64 {
    return if (db.c_dir[c] == 1) db.c_v2[c] else db.c_v1[c];
}

inline fn cIn(db: *const DBState, c: usize) i64 {
    return if (db.c_dir[c] == 1) db.c_v1[c] else db.c_v2[c];
}

fn cInputsKnown(db: *const DBState, c: usize, mark: i64) bool {
    const k = db.c_kind[c];
    if (k <= 1) return true;
    const inp: usize = @intCast(cIn(db, c));
    if (db.v_mark[inp] != mark and db.v_stay[inp] == 0 and db.v_det[inp] != -1) return false;
    if (k == 3) {
        const sc: usize = @intCast(db.c_scale[c]);
        const of: usize = @intCast(db.c_off[c]);
        if (db.v_mark[sc] != mark and db.v_stay[sc] == 0 and db.v_det[sc] != -1) return false;
        if (db.v_mark[of] != mark and db.v_stay[of] == 0 and db.v_det[of] != -1) return false;
    }
    return true;
}

fn chooseMethod(db: *DBState, c: usize, mark: i64) void {
    const k = db.c_kind[c];
    if (k <= 1) {
        const v: usize = @intCast(db.c_v2[c]);
        db.c_dir[c] = if (db.v_mark[v] != mark and db.c_str[c] < db.v_walk[v]) 1 else 0;
        return;
    }
    const v1: usize = @intCast(db.c_v1[c]);
    const v2: usize = @intCast(db.c_v2[c]);
    if (db.v_mark[v1] == mark) {
        db.c_dir[c] = if (db.v_mark[v2] != mark and db.c_str[c] < db.v_walk[v2]) 1 else 0;
        return;
    }
    if (db.v_mark[v2] == mark) {
        db.c_dir[c] = if (db.v_mark[v1] != mark and db.c_str[c] < db.v_walk[v1]) 2 else 0;
        return;
    }
    if (db.v_walk[v1] < db.v_walk[v2]) {
        db.c_dir[c] = if (db.c_str[c] < db.v_walk[v1]) 2 else 0;
    } else {
        db.c_dir[c] = if (db.c_str[c] < db.v_walk[v2]) 1 else 0;
    }
}

fn cExec(db: *DBState, c: usize) void {
    const k = db.c_kind[c];
    if (k == 2) {
        const v1: usize = @intCast(db.c_v1[c]);
        const v2: usize = @intCast(db.c_v2[c]);
        if (db.c_dir[c] == 1) {
            db.v_val[v2] = db.v_val[v1];
        } else {
            db.v_val[v1] = db.v_val[v2];
        }
    } else if (k == 3) {
        const s = db.v_val[@intCast(db.c_scale[c])];
        const o = db.v_val[@intCast(db.c_off[c])];
        const v1: usize = @intCast(db.c_v1[c]);
        const v2: usize = @intCast(db.c_v2[c]);
        if (db.c_dir[c] == 1) {
            db.v_val[v2] = db.v_val[v1] * s + o;
        } else {
            const d: i64 = if (s != 0) s else 1;
            db.v_val[v1] = @divTrunc(db.v_val[v2] - o, d);
        }
    }
}

fn recalc(db: *DBState, c: usize) void {
    const k = db.c_kind[c];
    const out_v: usize = @intCast(cOut(db, c));
    if (k <= 1) {
        db.v_walk[out_v] = db.c_str[c];
        db.v_stay[out_v] = if (k == 0) 1 else 0;
        if (db.v_stay[out_v] == 1) cExec(db, c);
        return;
    }
    const inp_v: usize = @intCast(cIn(db, c));
    var w = db.v_walk[inp_v];
    if (db.c_str[c] > w) w = db.c_str[c];
    db.v_walk[out_v] = w;
    var st = db.v_stay[inp_v];
    if (k == 3 and (db.v_stay[@intCast(db.c_scale[c])] == 0 or db.v_stay[@intCast(db.c_off[c])] == 0)) st = 0;
    db.v_stay[out_v] = st;
    if (st == 1) cExec(db, c);
}

fn incrementalAdd(db: *DBState, c_start: i64) void {
    db.mark_gen += 1;
    const mark = db.mark_gen;
    var overridden = c_start;
    var q: [512]i64 = undefined;
    while (overridden != -1) {
        const c = overridden;
        const cu: usize = @intCast(c);
        overridden = -1;
        chooseMethod(db, cu, mark);
        if (db.c_dir[cu] != 0) {
            const out_v = cOut(db, cu);
            const out_vu: usize = @intCast(out_v);
            db.v_mark[out_vu] = mark;
            overridden = db.v_det[out_vu];
            if (overridden != -1) {
                const ou: usize = @intCast(overridden);
                db.c_dir[ou] = 0;
                db.c_sat[ou] = 0;
            }
            db.v_det[out_vu] = c;
            db.c_sat[cu] = 1;
            var qlen: usize = 1;
            q[0] = out_v;
            var qi: usize = 0;
            while (qi < qlen) : (qi += 1) {
                const v: usize = @intCast(q[qi]);
                var ai = db.v_c_head[v];
                while (ai != -1) {
                    const aiu: usize = @intCast(ai);
                    const dc = db.adj_c[aiu];
                    const dcu: usize = @intCast(dc);
                    if (db.c_sat[dcu] == 1 and dc != db.v_det[v]) {
                        recalc(db, dcu);
                        q[qlen] = cOut(db, dcu);
                        qlen += 1;
                    }
                    ai = db.adj_next[aiu];
                }
            }
        }
    }
}

fn addConstraint(db: *DBState, kind: i64, str: i64, v1: i64, v2: i64, sc: i64, off: i64) i64 {
    const id = db.c_cnt;
    db.c_cnt += 1;
    db.c_kind[id] = kind;
    db.c_str[id] = str;
    db.c_dir[id] = 0;
    db.c_sat[id] = 0;
    db.c_v1[id] = v1;
    db.c_v2[id] = v2;
    db.c_scale[id] = sc;
    db.c_off[id] = off;
    const id_i64: i64 = @intCast(id);
    if (kind >= 2) linkVc(db, v1, id_i64);
    linkVc(db, v2, id_i64);
    if (kind == 3) {
        linkVc(db, sc, id_i64);
        linkVc(db, off, id_i64);
    }
    incrementalAdd(db, id_i64);
    return id_i64;
}

fn makePlanAndExec(db: *DBState, src_c: i64) i64 {
    db.mark_gen += 1;
    const mark = db.mark_gen;
    var todo: [512]i64 = undefined;
    var tlen: usize = 1;
    todo[0] = src_c;
    var executed: i64 = 0;
    var ti: usize = 0;
    while (ti < tlen) : (ti += 1) {
        const c: usize = @intCast(todo[ti]);
        const out_v: usize = @intCast(cOut(db, c));
        if (db.v_mark[out_v] != mark and cInputsKnown(db, c, mark)) {
            cExec(db, c);
            executed += 1;
            db.v_mark[out_v] = mark;
            var ai = db.v_c_head[out_v];
            while (ai != -1) {
                const aiu: usize = @intCast(ai);
                const dc = db.adj_c[aiu];
                const dcu: usize = @intCast(dc);
                if (db.c_sat[dcu] == 1 and dc != db.v_det[out_v]) {
                    todo[tlen] = dc;
                    tlen += 1;
                }
                ai = db.adj_next[aiu];
            }
        }
    }
    return executed;
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const db = try init.gpa.create(DBState);
    defer init.gpa.destroy(db);
    const db2 = try init.gpa.create(DBState);
    defer init.gpa.destroy(db2);
    db.* = .{};
    db2.* = .{};

    var total_exec: i64 = 0;
    var ck: i64 = 0;
    var rep: i64 = 0;
    while (rep < 120) : (rep += 1) {
        initDb(db);
        const n: usize = 100;
        var vars: [101]i64 = undefined;
        var i: usize = 0;
        while (i <= n) : (i += 1) {
            vars[i] = addVar(db, 0);
        }
        i = 0;
        while (i < n) : (i += 1) {
            _ = addConstraint(db, 2, 0, vars[i], vars[i + 1], -1, -1);
        }
        _ = addConstraint(db, 0, 4, -1, vars[n], -1, -1);
        const edit_c = addConstraint(db, 1, 1, -1, vars[0], -1, -1);
        var j: i64 = 0;
        while (j < 100) : (j += 1) {
            db.v_val[@intCast(vars[0])] = j + rep;
            total_exec += makePlanAndExec(db, edit_c);
            ck = @rem(ck * 31 + db.v_val[@intCast(vars[n])], mod_v);
        }

        initDb(db2);
        const scale_v = addVar(db2, 10);
        const off_v = addVar(db2, 1000);
        var dst: i64 = -1;
        var src: i64 = -1;
        var k: i64 = 0;
        while (k < @as(i64, @intCast(n))) : (k += 1) {
            src = addVar(db2, k);
            dst = addVar(db2, k);
            _ = addConstraint(db2, 0, 4, -1, src, -1, -1);
            _ = addConstraint(db2, 3, 0, src, dst, scale_v, off_v);
        }
        const edit_s = addConstraint(db2, 1, 1, -1, scale_v, -1, -1);
        db2.v_val[@intCast(scale_v)] = 5 + @rem(rep, 7);
        total_exec += makePlanAndExec(db2, edit_s);
        ck = @rem(ck * 31 + db2.v_val[@intCast(dst)], mod_v);

        const edit_o = addConstraint(db2, 1, 1, -1, off_v, -1, -1);
        db2.v_val[@intCast(off_v)] = 2000 + rep;
        total_exec += makePlanAndExec(db2, edit_o);
        ck = @rem(ck * 31 + db2.v_val[@intCast(dst)], mod_v);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_exec, ck });
    try writer.interface.flush();
}
