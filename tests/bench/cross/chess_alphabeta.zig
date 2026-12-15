const std = @import("std");

const ChessState = struct {
    board: [64]i32,
    zob: [13 * 64]i64,
    tt_key: [16384]i64,
    tt_val: [16384]i32,
    tt_depth: [16384]i32,
    tt_flag: [16384]i32,
    tt_move: [16384]i32,
    mv_buf: [16 * 128]i32,
    pval: [7]i32,
    nodes: i64,
    hash: i64,
};

const k_dr = [8]i32{ -2, -2, -1, -1, 1, 1, 2, 2 };
const k_df = [8]i32{ -1, 1, -2, 2, -2, 2, -1, 1 };
const s_dr = [8]i32{ -1, 1, 0, 0, -1, -1, 1, 1 };
const s_df = [8]i32{ 0, 0, -1, 1, -1, 1, -1, 1 };

fn evalBoard(cs: *const ChessState, stm: i32) i32 {
    var sc: i32 = 0;
    for (0..64) |sq| {
        const p = cs.board[sq];
        if (p != 0) {
            const r: i32 = @intCast(sq >> 3);
            const f: i32 = @intCast(sq & 7);
            const cr: i32 = if (r > 3) 7 - r else r;
            const cf: i32 = if (f > 3) 7 - f else f;
            const center = (cr + cf) * 4;
            if (p > 0) {
                sc += cs.pval[@intCast(p)] + center;
                if (p == 1) sc += (7 - r) * 5;
            } else {
                const ap = -p;
                sc -= cs.pval[@intCast(ap)] + center;
                if (ap == 1) sc -= r * 5;
            }
        }
    }
    return sc * stm;
}

fn genMoves(cs: *ChessState, ply: usize, stm: i32, caps_only: bool, tt_mv: i32) usize {
    const base = ply * 128;
    var cnt: usize = 0;
    for (0..64) |sq| {
        const p = cs.board[sq];
        if ((stm == 1 and p > 0) or (stm == -1 and p < 0)) {
            const ap = p * stm;
            const r: i32 = @intCast(sq >> 3);
            const f: i32 = @intCast(sq & 7);
            const sq_i: i32 = @intCast(sq);
            if (ap == 1) {
                const dr: i32 = if (stm == 1) -1 else 1;
                const nr = r + dr;
                if (nr >= 0 and nr < 8) {
                    if (!caps_only) {
                        const tsq: usize = @intCast(nr * 8 + f);
                        if (cs.board[tsq] == 0) {
                            var sc: i32 = if (nr == 0 or nr == 7) 800 else 10;
                            const mv = (sq_i << 6) | @as(i32, @intCast(tsq));
                            if (mv == tt_mv) sc += 10000;
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                            if ((stm == 1 and r == 6) or (stm == -1 and r == 1)) {
                                const tsq2: usize = @intCast((r + dr * 2) * 8 + f);
                                if (cs.board[tsq2] == 0) {
                                    const mv2 = (sq_i << 6) | @as(i32, @intCast(tsq2));
                                    const sc2: i32 = 15 + @as(i32, if (mv2 == tt_mv) 10000 else 0);
                                    cs.mv_buf[base + cnt] = (sc2 << 16) | mv2;
                                    cnt += 1;
                                }
                            }
                        }
                    }
                    var df: i32 = -1;
                    while (df <= 1) : (df += 2) {
                        const nf = f + df;
                        if (nf >= 0 and nf < 8) {
                            const tsq: usize = @intCast(nr * 8 + nf);
                            const tp = cs.board[tsq];
                            if (tp * stm < 0) {
                                const mv = (sq_i << 6) | @as(i32, @intCast(tsq));
                                const sc = 1000 + cs.pval[@intCast(-tp * stm)] - 10 + @as(i32, if (mv == tt_mv) 10000 else 0);
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                        }
                    }
                }
            } else if (ap == 2) {
                for (0..8) |k| {
                    const nr = r + k_dr[k];
                    const nf = f + k_df[k];
                    if (nr >= 0 and nr < 8 and nf >= 0 and nf < 8) {
                        const tsq: usize = @intCast(nr * 8 + nf);
                        const tp = cs.board[tsq];
                        const mv = (sq_i << 6) | @as(i32, @intCast(tsq));
                        if (tp == 0 and !caps_only) {
                            const sc: i32 = 25 + @as(i32, if (mv == tt_mv) 10000 else 0);
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                        } else if (tp * stm < 0) {
                            const sc = 1000 + cs.pval[@intCast(-tp * stm)] - 32 + @as(i32, if (mv == tt_mv) 10000 else 0);
                            cs.mv_buf[base + cnt] = (sc << 16) | mv;
                            cnt += 1;
                        }
                    }
                }
            } else if (ap == 6) {
                var dr: i32 = -1;
                while (dr <= 1) : (dr += 1) {
                    var df: i32 = -1;
                    while (df <= 1) : (df += 1) {
                        if (dr != 0 or df != 0) {
                            const nr = r + dr;
                            const nf = f + df;
                            if (nr >= 0 and nr < 8 and nf >= 0 and nf < 8) {
                                const tsq: usize = @intCast(nr * 8 + nf);
                                const tp = cs.board[tsq];
                                const mv = (sq_i << 6) | @as(i32, @intCast(tsq));
                                if (tp == 0 and !caps_only) {
                                    const sc: i32 = 5 + @as(i32, if (mv == tt_mv) 10000 else 0);
                                    cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                    cnt += 1;
                                } else if (tp * stm < 0) {
                                    const sc = 1000 + cs.pval[@intCast(-tp * stm)] - 200 + @as(i32, if (mv == tt_mv) 10000 else 0);
                                    cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                    cnt += 1;
                                }
                            }
                        }
                    }
                }
            } else {
                const d_beg: usize = if (ap == 3) 4 else 0;
                const d_end: usize = if (ap == 4) 4 else 8;
                for (d_beg..d_end) |d| {
                    const dr = s_dr[d];
                    const df = s_df[d];
                    var nr = r + dr;
                    var nf = f + df;
                    while (nr >= 0 and nr < 8 and nf >= 0 and nf < 8) {
                        const tsq: usize = @intCast(nr * 8 + nf);
                        const tp = cs.board[tsq];
                        const mv = (sq_i << 6) | @as(i32, @intCast(tsq));
                        if (tp == 0) {
                            if (!caps_only) {
                                const sc: i32 = 20 + @as(i32, if (mv == tt_mv) 10000 else 0);
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                            nr += dr;
                            nf += df;
                        } else {
                            if (tp * stm < 0) {
                                const sc = 1000 + cs.pval[@intCast(-tp * stm)] - ap * 10 + @as(i32, if (mv == tt_mv) 10000 else 0);
                                cs.mv_buf[base + cnt] = (sc << 16) | mv;
                                cnt += 1;
                            }
                            break;
                        }
                    }
                }
            }
        }
    }
    return cnt;
}

fn qsearch(cs: *ChessState, ply: usize, alpha_in: i32, beta: i32, stm: i32) i32 {
    cs.nodes += 1;
    var alpha = alpha_in;
    const stand_pat = evalBoard(cs, stm);
    if (stand_pat >= beta) return beta;
    if (stand_pat > alpha) alpha = stand_pat;
    if (ply >= 12) return alpha;
    const cnt = genMoves(cs, ply, stm, true, 0);
    const base = ply * 128;
    for (0..cnt) |i| {
        var best_j = i;
        var best_s = cs.mv_buf[base + i];
        for (i + 1..cnt) |j| {
            if (cs.mv_buf[base + j] > best_s) {
                best_s = cs.mv_buf[base + j];
                best_j = j;
            }
        }
        cs.mv_buf[base + best_j] = cs.mv_buf[base + i];
        cs.mv_buf[base + i] = best_s;
        const mv = best_s & 4095;
        const from_sq: usize = @intCast(mv >> 6);
        const to_sq: usize = @intCast(mv & 63);
        const mover = cs.board[from_sq];
        const cap = cs.board[to_sq];
        if (cap == 6 or cap == -6) return 19000 - @as(i32, @intCast(ply));
        const old_h = cs.hash;
        const new_p: i32 = if ((mover == 1 and (to_sq >> 3) == 0) or (mover == -1 and (to_sq >> 3) == 7)) 5 * stm else mover;
        cs.board[from_sq] = 0;
        cs.board[to_sq] = new_p;
        cs.hash = old_h ^ cs.zob[@as(usize, @intCast(mover + 6)) * 64 + from_sq] ^ cs.zob[@as(usize, @intCast(cap + 6)) * 64 + to_sq] ^ cs.zob[@as(usize, @intCast(new_p + 6)) * 64 + to_sq];
        const score = -qsearch(cs, ply + 1, -beta, -alpha, -stm);
        cs.board[from_sq] = mover;
        cs.board[to_sq] = cap;
        cs.hash = old_h;
        if (score >= beta) return beta;
        if (score > alpha) alpha = score;
    }
    return alpha;
}

fn alphabeta(cs: *ChessState, ply: usize, depth: i32, alpha_in: i32, beta_in: i32, stm: i32) i32 {
    if (depth <= 0) return qsearch(cs, ply, alpha_in, beta_in, stm);
    cs.nodes += 1;
    var alpha = alpha_in;
    var beta = beta_in;
    const orig_alpha = alpha;
    const key = cs.hash ^ @as(i64, stm + 2);
    const idx: usize = @intCast(key & 16383);
    var tt_mv: i32 = 0;
    if (cs.tt_flag[idx] != 0 and cs.tt_key[idx] == key) {
        tt_mv = cs.tt_move[idx];
        if (cs.tt_depth[idx] >= depth) {
            const tv = cs.tt_val[idx];
            const tf = cs.tt_flag[idx];
            if (tf == 1) return tv;
            if (tf == 2 and tv > alpha) alpha = tv;
            if (tf == 3 and tv < beta) beta = tv;
            if (alpha >= beta) return tv;
        }
    }
    const cnt = genMoves(cs, ply, stm, false, tt_mv);
    if (cnt == 0) return 0;
    const base = ply * 128;
    var best_val: i32 = -50000;
    var best_mv: i32 = 0;
    for (0..cnt) |i| {
        var best_j = i;
        var best_s = cs.mv_buf[base + i];
        for (i + 1..cnt) |j| {
            if (cs.mv_buf[base + j] > best_s) {
                best_s = cs.mv_buf[base + j];
                best_j = j;
            }
        }
        cs.mv_buf[base + best_j] = cs.mv_buf[base + i];
        cs.mv_buf[base + i] = best_s;
        const mv = best_s & 4095;
        const from_sq: usize = @intCast(mv >> 6);
        const to_sq: usize = @intCast(mv & 63);
        const mover = cs.board[from_sq];
        const cap = cs.board[to_sq];
        if (cap == 6 or cap == -6) return 19000 - @as(i32, @intCast(ply));
        const old_h = cs.hash;
        const new_p: i32 = if ((mover == 1 and (to_sq >> 3) == 0) or (mover == -1 and (to_sq >> 3) == 7)) 5 * stm else mover;
        cs.board[from_sq] = 0;
        cs.board[to_sq] = new_p;
        cs.hash = old_h ^ cs.zob[@as(usize, @intCast(mover + 6)) * 64 + from_sq] ^ cs.zob[@as(usize, @intCast(cap + 6)) * 64 + to_sq] ^ cs.zob[@as(usize, @intCast(new_p + 6)) * 64 + to_sq];
        const score = -alphabeta(cs, ply + 1, depth - 1, -beta, -alpha, -stm);
        cs.board[from_sq] = mover;
        cs.board[to_sq] = cap;
        cs.hash = old_h;
        if (score > best_val) {
            best_val = score;
            best_mv = mv;
        }
        if (score > alpha) alpha = score;
        if (alpha >= beta) break;
    }
    cs.tt_key[idx] = key;
    cs.tt_val[idx] = best_val;
    cs.tt_depth[idx] = depth;
    cs.tt_flag[idx] = if (best_val <= orig_alpha) 3 else if (best_val >= beta) 2 else 1;
    cs.tt_move[idx] = best_mv;
    return best_val;
}

fn setupPosition(cs: *ChessState, pos_id: i64) void {
    @memset(&cs.board, 0);
    cs.board[60] = 6;
    cs.board[4] = -6;
    var rng: i64 = 1000003 + pos_id * 97777;
    const w_pcs = [5]i32{ 4, 4, 5, 3, 2 };
    for (w_pcs) |pc| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var wsq: usize = 32 + @as(usize, @intCast(@rem(rng, 32)));
        while (cs.board[wsq] != 0) wsq = 32 + ((wsq + 1) % 32);
        cs.board[wsq] = pc;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var bsq: usize = @intCast(@rem(rng, 32));
        while (cs.board[bsq] != 0) bsq = (bsq + 1) % 32;
        cs.board[bsq] = -pc;
    }
    for (0..5) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var wsq: usize = 32 + @as(usize, @intCast(@rem(rng, 24)));
        while (cs.board[wsq] != 0) wsq = 32 + ((wsq + 1) % 24);
        cs.board[wsq] = 1;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var bsq: usize = 8 + @as(usize, @intCast(@rem(rng, 24)));
        while (cs.board[bsq] != 0) bsq = 8 + ((bsq + 1) % 24);
        cs.board[bsq] = -1;
    }
    var h: i64 = 0;
    for (0..64) |i| {
        h ^= cs.zob[@as(usize, @intCast(cs.board[i] + 6)) * 64 + i];
    }
    cs.hash = h;
}

pub fn main(init: std.process.Init) !void {
    const cs = try init.gpa.create(ChessState);
    defer init.gpa.destroy(cs);
    cs.* = std.mem.zeroes(ChessState);
    cs.pval = .{ 0, 100, 320, 330, 500, 900, 20000 };

    var rng: i64 = 88776655;
    for (0..13 * 64) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const hi = rng;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const lo = rng;
        cs.zob[i] = ((hi & 1073741823) << 31) | lo;
    }

    const mod_v: i64 = 1000000007;
    var ck: i64 = 0;
    for (0..6) |pos| {
        @memset(&cs.tt_flag, 0);
        @memset(&cs.tt_depth, -1);
        setupPosition(cs, @intCast(pos));
        const score = alphabeta(cs, 0, 4, -40000, 40000, 1);
        const best_mv = cs.tt_move[@intCast((cs.hash ^ 3) & 16383)];
        ck = @rem(ck * 31 + @as(i64, score + 50000) * 17 + @as(i64, best_mv), mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ cs.nodes, ck });
    try writer.interface.flush();
}
