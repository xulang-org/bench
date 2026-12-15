const std = @import("std");

const N_NODES: usize = 5;
const MAX_LOG: usize = 32768;
const Q_CAP: usize = 128;

const MsgQueue = struct {
    m_type: [Q_CAP]i32 = undefined,
    m_src: [Q_CAP]i32 = undefined,
    m_dst: [Q_CAP]i32 = undefined,
    m_term: [Q_CAP]i32 = undefined,
    m_a: [Q_CAP]i32 = undefined,
    m_b: [Q_CAP]i32 = undefined,
    m_c: [Q_CAP]i32 = undefined,
    m_e: [Q_CAP]i32 = undefined,
    m_deliver: [Q_CAP]i32 = @splat(-1),
    m_d: [Q_CAP]i64 = undefined,

    fn enqueue(self: *MsgQueue, mt: i32, src: i32, dst: i32, mterm: i32, ma: i32, mb: i32, mc: i32, md: i64, me: i32, del: i32) void {
        for (0..Q_CAP) |s| {
            if (self.m_deliver[s] == -1) {
                self.m_type[s] = mt;
                self.m_src[s] = src;
                self.m_dst[s] = dst;
                self.m_term[s] = mterm;
                self.m_a[s] = ma;
                self.m_b[s] = mb;
                self.m_c[s] = mc;
                self.m_d[s] = md;
                self.m_e[s] = me;
                self.m_deliver[s] = del;
                return;
            }
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1_000_000_007;
    const n_ticks: i32 = 24000;

    var role: [N_NODES]i32 = @splat(0);
    var term: [N_NODES]i32 = @splat(0);
    var voted_for: [N_NODES]i32 = @splat(-1);
    var votes_got: [N_NODES]i32 = @splat(0);
    var elec_timer: [N_NODES]i32 = undefined;
    var commit_idx: [N_NODES]i32 = @splat(0);
    var last_applied: [N_NODES]i32 = @splat(0);
    var log_len: [N_NODES]i32 = @splat(1);
    var isolated: [N_NODES]i32 = @splat(0);
    for (0..N_NODES) |i| {
        elec_timer[i] = 5 + @as(i32, @intCast(i)) * 3;
    }

    var mq = MsgQueue{};

    const log_term = try alloc.alloc(i32, N_NODES * MAX_LOG);
    defer alloc.free(log_term);
    @memset(log_term, 0);
    const log_cmd = try alloc.alloc(i64, N_NODES * MAX_LOG);
    defer alloc.free(log_cmd);
    @memset(log_cmd, 0);

    var next_idx: [N_NODES * N_NODES]i32 = @splat(1);
    var match_idx: [N_NODES * N_NODES]i32 = @splat(0);
    var kv: [N_NODES * 64]i64 = @splat(0);

    var rng: i64 = 718_293_045;
    var total_committed: i64 = 0;
    var ck: i64 = 0;
    var cur_leader: i32 = -1;

    var tick: i32 = 0;
    while (tick < n_ticks) : (tick += 1) {
        for (0..N_NODES) |ni| isolated[ni] = 0;
        const tick_mod = @rem(tick, 500);
        if (tick_mod >= 220 and tick_mod < 280) {
            const epoch = @divTrunc(tick, 500);
            const bad1: usize = @intCast(@rem(epoch * 2, @as(i32, N_NODES)));
            isolated[bad1] = 1;
            if ((epoch & 1) == 0) isolated[(bad1 + 1) % N_NODES] = 1;
        }
        if (cur_leader != -1) {
            const cl: usize = @intCast(cur_leader);
            if (role[cl] == 2 and isolated[cl] == 0) {
                if (log_len[cl] - commit_idx[cl] < 16 and log_len[cl] < @as(i32, MAX_LOG) - 2) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    const op = @rem(rng, 3);
                    const key = (rng >> 8) & 63;
                    const val = 1 + @rem(rng >> 14, 997);
                    const idx = log_len[cl];
                    const off = cl * MAX_LOG + @as(usize, @intCast(idx));
                    log_term[off] = term[cl];
                    log_cmd[off] = op * 640000 + key * 10000 + val;
                    log_len[cl] = idx + 1;
                    match_idx[cl * N_NODES + cl] = idx;
                }
            }
        }
        for (0..Q_CAP) |qi| {
            if (mq.m_deliver[qi] != -1 and mq.m_deliver[qi] <= tick) {
                const mt = mq.m_type[qi];
                const src = mq.m_src[qi];
                const dst = mq.m_dst[qi];
                const mterm = mq.m_term[qi];
                const ma = mq.m_a[qi];
                const mb = mq.m_b[qi];
                const mc = mq.m_c[qi];
                const me = mq.m_e[qi];
                const md = mq.m_d[qi];
                mq.m_deliver[qi] = -1;
                const src_u: usize = @intCast(src);
                const dst_u: usize = @intCast(dst);
                if (isolated[src_u] == 0 and isolated[dst_u] == 0) {
                    if (mterm > term[dst_u]) {
                        term[dst_u] = mterm;
                        role[dst_u] = 0;
                        voted_for[dst_u] = -1;
                        if (dst == cur_leader) cur_leader = -1;
                    }
                    if (mt == 0) {
                        const my_li = log_len[dst_u] - 1;
                        const my_lt = log_term[dst_u * MAX_LOG + @as(usize, @intCast(my_li))];
                        const up = (mb > my_lt) or (mb == my_lt and ma >= my_li);
                        var granted: i32 = 0;
                        if (mterm >= term[dst_u] and (voted_for[dst_u] == -1 or voted_for[dst_u] == src) and up) {
                            voted_for[dst_u] = src;
                            elec_timer[dst_u] = 18 + @rem(dst * 3 + (tick & 7), 7);
                            granted = 1;
                        }
                        mq.enqueue(1, dst, src, term[dst_u], granted, 0, 0, 0, 0, tick + 1);
                    } else if (mt == 1) {
                        if (role[dst_u] == 1 and mterm == term[dst_u] and ma == 1) {
                            votes_got[dst_u] += 1;
                            if (votes_got[dst_u] >= 3) {
                                role[dst_u] = 2;
                                cur_leader = dst;
                                for (0..N_NODES) |p| {
                                    next_idx[dst_u * N_NODES + p] = log_len[dst_u];
                                    match_idx[dst_u * N_NODES + p] = if (p == dst_u) log_len[dst_u] - 1 else 0;
                                }
                            }
                        }
                    } else if (mt == 2) {
                        var ok: i32 = 0;
                        var ack_idx = log_len[dst_u] - 1;
                        if (mterm >= term[dst_u]) {
                            role[dst_u] = 0;
                            elec_timer[dst_u] = 12 + @rem(dst * 5 + (tick & 7), 8);
                            if (ma < log_len[dst_u] and log_term[dst_u * MAX_LOG + @as(usize, @intCast(ma))] == mb) {
                                ok = 1;
                                if (mc > 0) {
                                    const ni_idx = ma + 1;
                                    if (ni_idx < @as(i32, MAX_LOG)) {
                                        const ni_u: usize = @intCast(ni_idx);
                                        log_term[dst_u * MAX_LOG + ni_u] = mc;
                                        log_cmd[dst_u * MAX_LOG + ni_u] = md;
                                        log_len[dst_u] = ni_idx + 1;
                                    }
                                    ack_idx = ma + 1;
                                } else {
                                    ack_idx = ma;
                                }
                                const new_c = @min(me, log_len[dst_u] - 1);
                                if (new_c > commit_idx[dst_u]) commit_idx[dst_u] = new_c;
                            } else if (ma < log_len[dst_u]) {
                                ack_idx = ma;
                            }
                        }
                        mq.enqueue(3, dst, src, term[dst_u], ok, ack_idx, 0, 0, 0, tick + 1);
                    } else {
                        if (role[dst_u] == 2 and mterm == term[dst_u]) {
                            const idx_p = dst_u * N_NODES + src_u;
                            if (ma == 1) {
                                if (mb > match_idx[idx_p]) match_idx[idx_p] = mb;
                                if (mb + 1 > next_idx[idx_p]) next_idx[idx_p] = mb + 1;
                                var nn = log_len[dst_u] - 1;
                                while (nn > commit_idx[dst_u]) : (nn -= 1) {
                                    if (log_term[dst_u * MAX_LOG + @as(usize, @intCast(nn))] == term[dst_u]) {
                                        var cnt: i32 = 0;
                                        for (0..N_NODES) |p| {
                                            if (match_idx[dst_u * N_NODES + p] >= nn) cnt += 1;
                                        }
                                        if (cnt >= 3) {
                                            commit_idx[dst_u] = nn;
                                            break;
                                        }
                                    }
                                }
                            } else {
                                if (mb > 0 and mb < next_idx[idx_p]) {
                                    next_idx[idx_p] = mb;
                                } else if (next_idx[idx_p] > 1) {
                                    next_idx[idx_p] -= 1;
                                }
                            }
                        }
                    }
                }
            }
        }
        for (0..N_NODES) |nd| {
            const nd_i: i32 = @intCast(nd);
            if (role[nd] == 2) {
                for (0..N_NODES) |p| {
                    if (p != nd) {
                        const nx = next_idx[nd * N_NODES + p];
                        const pi = nx - 1;
                        const pt = log_term[nd * MAX_LOG + @as(usize, @intCast(pi))];
                        const nx_u: usize = @intCast(nx);
                        const et: i32 = if (nx < log_len[nd]) log_term[nd * MAX_LOG + nx_u] else 0;
                        const ec: i64 = if (nx < log_len[nd]) log_cmd[nd * MAX_LOG + nx_u] else 0;
                        mq.enqueue(2, nd_i, @intCast(p), term[nd], pi, pt, et, ec, commit_idx[nd], tick + 1);
                    }
                }
            } else {
                elec_timer[nd] -= 1;
                if (elec_timer[nd] <= 0) {
                    term[nd] += 1;
                    role[nd] = 1;
                    voted_for[nd] = nd_i;
                    votes_got[nd] = 1;
                    elec_timer[nd] = 25 + @rem(nd_i * 5 + (tick & 7), 9);
                    const li = log_len[nd] - 1;
                    const lt = log_term[nd * MAX_LOG + @as(usize, @intCast(li))];
                    for (0..N_NODES) |p| {
                        if (p != nd) {
                            mq.enqueue(0, nd_i, @intCast(p), term[nd], li, lt, 0, 0, 0, tick + 1);
                        }
                    }
                }
            }
            while (last_applied[nd] < commit_idx[nd]) {
                last_applied[nd] += 1;
                const ai = last_applied[nd];
                const cmd = log_cmd[nd * MAX_LOG + @as(usize, @intCast(ai))];
                const op = @divTrunc(cmd, 640000);
                const rem = @rem(cmd, 640000);
                const key = @divTrunc(rem, 10000);
                const val = @rem(rem, 10000);
                const kidx = nd * 64 + @as(usize, @intCast(key));
                if (op == 0) {
                    kv[kidx] = val;
                } else if (op == 1) {
                    kv[kidx] = @rem(kv[kidx] + val, 1_000_000);
                } else {
                    kv[kidx] ^= val;
                }
                total_committed += 1;
                ck = @rem(ck * 31 + @as(i64, nd_i) * 7 + @as(i64, ai) + kv[kidx], mod_v);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_committed, ck });
    try writer.interface.flush();
}
