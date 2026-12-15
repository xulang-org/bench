const std = @import("std");

inline fn litVar(lit: i64) usize {
    return @intCast(lit >> 1);
}

inline fn litNeg(lit: i64) i64 {
    return lit ^ 1;
}

inline fn litVal(assign: []const i64, lit: i64) i64 {
    const v = assign[@intCast(lit >> 1)];
    if (v == -1) return -1;
    return if ((lit & 1) == 0) v else (1 - v);
}

inline fn linkWatch(w_head: []i32, w_next: []i32, slot: usize, lit: i64) void {
    const ul: usize = @intCast(lit);
    w_next[slot] = w_head[ul];
    w_head[ul] = @intCast(slot);
}

fn solveCnf(
    alloc: std.mem.Allocator,
    n_vars: usize,
    orig_lits: []const i64,
    orig_off: []const usize,
    orig_len: []const usize,
    n_orig: usize,
) !i64 {
    const max_clauses: usize = 8192;
    const max_lits: usize = 65536;

    const c_off = try alloc.alloc(usize, max_clauses);
    defer alloc.free(c_off);
    const c_len = try alloc.alloc(usize, max_clauses);
    defer alloc.free(c_len);
    const c_w0 = try alloc.alloc(usize, max_clauses);
    defer alloc.free(c_w0);
    const c_w1 = try alloc.alloc(usize, max_clauses);
    defer alloc.free(c_w1);
    const lits = try alloc.alloc(i64, max_lits);
    defer alloc.free(lits);
    const w_head = try alloc.alloc(i32, n_vars * 2);
    defer alloc.free(w_head);
    @memset(w_head, -1);
    const w_next = try alloc.alloc(i32, max_clauses * 2);
    defer alloc.free(w_next);
    @memset(w_next, -1);

    var n_clauses: usize = 0;
    var lit_top: usize = 0;
    for (0..n_orig) |ci| {
        const cl = orig_len[ci];
        const co = orig_off[ci];
        c_off[ci] = lit_top;
        c_len[ci] = cl;
        for (0..cl) |k| {
            lits[lit_top + k] = orig_lits[co + k];
        }
        lit_top += cl;
        if (cl >= 2) {
            c_w0[ci] = 0;
            c_w1[ci] = 1;
            linkWatch(w_head, w_next, ci * 2, litNeg(lits[c_off[ci]]));
            linkWatch(w_head, w_next, ci * 2 + 1, litNeg(lits[c_off[ci] + 1]));
        }
        n_clauses += 1;
    }

    var assign: [64]i64 = @splat(-1);
    var act: [64]i64 = @splat(0);
    var trail: [64]i64 = @splat(0);
    var learnt: [68]i64 = @splat(0);
    var level: [64]usize = @splat(0);
    var reason: [64]i32 = @splat(-1);
    var seen: [64]u8 = @splat(0);
    var trail_lim: [64]usize = @splat(0);

    for (0..lit_top) |i| {
        act[litVar(lits[i])] += 1;
    }

    var trail_sz: usize = 0;
    var qhead: usize = 0;
    var cur_lvl: usize = 0;
    var conflicts: i64 = 0;
    var act_inc: i64 = 16;

    for (0..n_orig) |ci| {
        if (c_len[ci] == 1) {
            const lit = lits[c_off[ci]];
            const v = litVar(lit);
            const want = 1 - (lit & 1);
            if (assign[v] == -1) {
                assign[v] = want;
                level[v] = 0;
                reason[v] = @intCast(ci);
                trail[trail_sz] = lit;
                trail_sz += 1;
            } else if (assign[v] != want) {
                return -(conflicts + 1);
            }
        }
    }

    while (true) {
        var confl: i32 = -1;
        while (qhead < trail_sz and confl == -1) {
            const p_lit = trail[qhead];
            qhead += 1;
            const p_idx: usize = @intCast(p_lit);
            var slot = w_head[p_idx];
            w_head[p_idx] = -1;
            while (slot != -1) {
                const su: usize = @intCast(slot);
                const nxt_slot = w_next[su];
                const c = su >> 1;
                const which = su & 1;
                const off = c_off[c];
                const cl = c_len[c];
                const w0 = c_w0[c];
                const w1 = c_w1[c];
                const other_idx = if (which == 0) w1 else w0;
                const false_idx = if (which == 0) w0 else w1;
                const first = lits[off + other_idx];
                if (litVal(&assign, first) == 1) {
                    linkWatch(w_head, w_next, su, p_lit);
                } else {
                    var found: i32 = -1;
                    for (0..cl) |k| {
                        if (k != other_idx and k != false_idx and litVal(&assign, lits[off + k]) != 0) {
                            found = @intCast(k);
                            break;
                        }
                    }
                    if (found != -1) {
                        const fu: usize = @intCast(found);
                        if (which == 0) c_w0[c] = fu else c_w1[c] = fu;
                        linkWatch(w_head, w_next, su, litNeg(lits[off + fu]));
                    } else {
                        linkWatch(w_head, w_next, su, p_lit);
                        if (litVal(&assign, first) == 0) {
                            confl = @intCast(c);
                            var rem = nxt_slot;
                            while (rem != -1) {
                                const ru: usize = @intCast(rem);
                                const rn = w_next[ru];
                                linkWatch(w_head, w_next, ru, p_lit);
                                rem = rn;
                            }
                            break;
                        } else {
                            const v = litVar(first);
                            assign[v] = 1 - (first & 1);
                            level[v] = cur_lvl;
                            reason[v] = @intCast(c);
                            trail[trail_sz] = first;
                            trail_sz += 1;
                        }
                    }
                }
                slot = nxt_slot;
            }
        }
        if (confl != -1) {
            conflicts += 1;
            if (cur_lvl == 0) {
                return -(conflicts + 1);
            }
            @memset(seen[0..n_vars], 0);
            var l_len: usize = 1;
            var counter: i32 = 0;
            var c_cur: usize = @intCast(confl);
            var ti: usize = trail_sz - 1;
            var p_lit: i64 = -1;
            while (true) {
                const off = c_off[c_cur];
                const cl = c_len[c_cur];
                for (0..cl) |k| {
                    const ql = lits[off + k];
                    const qv = litVar(ql);
                    if (seen[qv] == 0 and level[qv] > 0 and (p_lit == -1 or qv != litVar(p_lit))) {
                        seen[qv] = 1;
                        act[qv] += act_inc;
                        if (level[qv] == cur_lvl) {
                            counter += 1;
                        } else {
                            learnt[l_len] = ql;
                            l_len += 1;
                        }
                    }
                }
                while (seen[litVar(trail[ti])] == 0) {
                    ti -= 1;
                }
                p_lit = trail[ti];
                if (ti > 0) ti -= 1;
                const pv = litVar(p_lit);
                seen[pv] = 0;
                counter -= 1;
                if (counter <= 0) break;
                c_cur = @intCast(reason[pv]);
            }
            learnt[0] = litNeg(p_lit);
            var bt_lvl: usize = 0;
            var bt_idx: usize = 1;
            if (l_len > 1) {
                for (1..l_len) |k| {
                    const lv = level[litVar(learnt[k])];
                    if (lv > bt_lvl) {
                        bt_lvl = lv;
                        bt_idx = k;
                    }
                }
                const tmp = learnt[1];
                learnt[1] = learnt[bt_idx];
                learnt[bt_idx] = tmp;
            }
            while (trail_sz > trail_lim[bt_lvl]) {
                trail_sz -= 1;
                const tv = litVar(trail[trail_sz]);
                assign[tv] = -1;
                reason[tv] = -1;
            }
            cur_lvl = bt_lvl;
            qhead = trail_sz;
            var nc: i32 = -1;
            if (n_clauses < max_clauses and lit_top + l_len <= max_lits) {
                const ncu = n_clauses;
                n_clauses += 1;
                nc = @intCast(ncu);
                c_off[ncu] = lit_top;
                c_len[ncu] = l_len;
                for (0..l_len) |k| {
                    lits[lit_top + k] = learnt[k];
                }
                lit_top += l_len;
                if (l_len >= 2) {
                    c_w0[ncu] = 0;
                    c_w1[ncu] = 1;
                    linkWatch(w_head, w_next, ncu * 2, litNeg(lits[c_off[ncu]]));
                    linkWatch(w_head, w_next, ncu * 2 + 1, litNeg(lits[c_off[ncu] + 1]));
                }
            }
            const a_lit = learnt[0];
            const av = litVar(a_lit);
            assign[av] = 1 - (a_lit & 1);
            level[av] = cur_lvl;
            reason[av] = nc;
            trail[trail_sz] = a_lit;
            trail_sz += 1;
            act_inc += 2;
            if (act_inc > 4096) {
                for (0..n_vars) |i| act[i] >>= 2;
                act_inc >>= 2;
            }
        } else {
            var best_v: i32 = -1;
            var best_a: i64 = -1;
            for (0..n_vars) |i| {
                if (assign[i] == -1 and act[i] > best_a) {
                    best_a = act[i];
                    best_v = @intCast(i);
                }
            }
            if (best_v == -1) {
                for (0..n_orig) |ci| {
                    const co = orig_off[ci];
                    const cl = orig_len[ci];
                    var sat_c = false;
                    for (0..cl) |k| {
                        if (litVal(&assign, orig_lits[co + k]) == 1) {
                            sat_c = true;
                            break;
                        }
                    }
                    if (!sat_c) return -999999;
                }
                var m_hash: i64 = 0;
                for (0..n_vars) |i| {
                    m_hash = (m_hash * 3 + assign[i] + 1) & 65535;
                }
                return conflicts * 65536 + m_hash;
            }
            trail_lim[cur_lvl] = trail_sz;
            cur_lvl += 1;
            const bv: usize = @intCast(best_v);
            const d_lit: i64 = @as(i64, best_v) * 2 + @as(i64, best_v & 1);
            assign[bv] = 1 - (d_lit & 1);
            level[bv] = cur_lvl;
            reason[bv] = -1;
            trail[trail_sz] = d_lit;
            trail_sz += 1;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1_000_000_007;
    var orig_lits: [4096]i64 = undefined;
    var orig_off: [1024]usize = undefined;
    var orig_len: [1024]usize = undefined;

    var rng: i64 = 42424242;
    var sat_count: i64 = 0;
    var ck: i64 = 0;

    for (0..480) |inst| {
        var n_vars: usize = 0;
        var n_cl: usize = 0;
        var lpos: usize = 0;

        if ((inst % 3) == 0) {
            const nv: usize = 12;
            n_vars = nv * 3;
            for (0..nv) |v| {
                orig_off[n_cl] = lpos;
                orig_len[n_cl] = 3;
                const vi: i64 = @intCast(v);
                orig_lits[lpos] = (vi * 3) * 2;
                orig_lits[lpos + 1] = (vi * 3 + 1) * 2;
                orig_lits[lpos + 2] = (vi * 3 + 2) * 2;
                lpos += 3;
                n_cl += 1;
            }
            const n_edges: usize = 30 + (inst % 14);
            for (0..n_edges) |_| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const u: usize = @intCast(@rem(rng, @as(i64, @intCast(nv))));
                rng = (rng * 1103515245 + 12345) & 2147483647;
                var w: usize = @intCast(@rem(rng, @as(i64, @intCast(nv))));
                if (w == u) w = (w + 1) % nv;
                for (0..3) |c| {
                    orig_off[n_cl] = lpos;
                    orig_len[n_cl] = 2;
                    orig_lits[lpos] = @intCast((u * 3 + c) * 2 + 1);
                    orig_lits[lpos + 1] = @intCast((w * 3 + c) * 2 + 1);
                    lpos += 2;
                    n_cl += 1;
                }
            }
        } else {
            n_vars = 40;
            const nvi: i64 = @intCast(n_vars);
            const m_cl: usize = 172 + (inst % 25);
            for (0..m_cl) |_| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const v0: i64 = @rem(rng, nvi);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                var v1: i64 = @rem(rng, nvi);
                if (v1 == v0) v1 = @rem(v1 + 1, nvi);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                var v2: i64 = @rem(rng, nvi);
                while (v2 == v0 or v2 == v1) v2 = @rem(v2 + 1, nvi);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const s0: i64 = (rng >> 4) & 1;
                const s1: i64 = (rng >> 5) & 1;
                const s2: i64 = (rng >> 6) & 1;
                orig_off[n_cl] = lpos;
                orig_len[n_cl] = 3;
                orig_lits[lpos] = v0 * 2 + s0;
                orig_lits[lpos + 1] = v1 * 2 + s1;
                orig_lits[lpos + 2] = v2 * 2 + s2;
                lpos += 3;
                n_cl += 1;
            }
        }

        const res = try solveCnf(init.gpa, n_vars, &orig_lits, &orig_off, &orig_len, n_cl);
        if (res == -999999) std.process.exit(1);
        if (res >= 0) {
            sat_count += 1;
            ck = @rem(ck * 31 + res, mod_v);
        } else {
            ck = @rem(ck * 31 - res, mod_v);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ sat_count, ck });
    try writer.interface.flush();
}
