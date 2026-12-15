const std = @import("std");

const MOD_V: i64 = 1000000007;
const N_WORKERS: usize = 8;
const N_BATCHES: usize = 64;
const N_CMDS: usize = 20480;
const HT_CAP: usize = 1024;

fn BoundedChan(comptime T: type, comptime cap: usize) type {
    return struct {
        mu: std.Io.Mutex = .init,
        not_empty: std.Io.Condition = .init,
        not_full: std.Io.Condition = .init,
        buf: [cap]T = undefined,
        head: usize = 0,
        count: usize = 0,

        pub fn send(self: *@This(), io: std.Io, v: T) void {
            self.mu.lockUncancelable(io);
            defer self.mu.unlock(io);
            while (self.count >= cap) {
                self.not_full.waitUncancelable(io, &self.mu);
            }
            self.buf[(self.head + self.count) % cap] = v;
            self.count += 1;
            self.not_empty.signal(io);
        }

        pub fn recv(self: *@This(), io: std.Io) T {
            self.mu.lockUncancelable(io);
            defer self.mu.unlock(io);
            while (self.count == 0) {
                self.not_empty.waitUncancelable(io, &self.mu);
            }
            const v = self.buf[self.head];
            self.head = (self.head + 1) % cap;
            self.count -= 1;
            self.not_full.signal(io);
            return v;
        }
    };
}

const JobChan = BoundedChan(i64, 16);
const ResChan = BoundedChan(i64, 64);

fn appendIntBytes(buf: []u8, pos: usize, val: i64) usize {
    var p = pos;
    var v = val;
    if (v == 0) {
        buf[p] = '0';
        return p + 1;
    }
    if (v < 0) {
        buf[p] = '-';
        p += 1;
        v = -v;
    }
    var div: i64 = 1;
    while (@divTrunc(v, div) >= 10) {
        div *= 10;
    }
    while (div > 0) {
        buf[p] = '0' + @as(u8, @intCast(@divTrunc(v, div)));
        p += 1;
        v = @rem(v, div);
        div = @divTrunc(div, 10);
    }
    return p;
}

fn workerFn(rx: *JobChan, res_ch: *ResChan, io: std.Io) void {
    var ht_state: [HT_CAP]u8 = undefined;
    var ht_key: [HT_CAP]i64 = undefined;
    var ht_val: [HT_CAP]i64 = undefined;
    var cmd_buf: [64]u8 = undefined;
    var resp_buf: [64]u8 = undefined;

    while (true) {
        const tid = rx.recv(io);
        if (tid < 0) break;

        @memset(&ht_state, 0);
        @memset(&ht_key, 0);
        @memset(&ht_val, 0);

        var rng: i64 = (tid + 1) * 1000003 + 314159;
        var lh: i64 = tid + 1;

        for (0..N_CMDS) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const op: usize = @intCast((rng >> 8) & 3);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const kid: usize = @intCast((rng >> 8) & 511);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const val: i64 = @rem(rng >> 8, 100000);

            var cp: usize = 0;
            cmd_buf[cp] = '*';
            cmd_buf[cp + 1] = if (op == 0) '3' else '2';
            cmd_buf[cp + 2] = '\r';
            cmd_buf[cp + 3] = '\n';
            cp += 4;
            if (op == 0) {
                @memcpy(cmd_buf[cp .. cp + 9], "$3\r\nSET\r\n");
                cp += 9;
            } else if (op == 1) {
                @memcpy(cmd_buf[cp .. cp + 9], "$3\r\nGET\r\n");
                cp += 9;
            } else if (op == 2) {
                @memcpy(cmd_buf[cp .. cp + 10], "$4\r\nINCR\r\n");
                cp += 10;
            } else {
                @memcpy(cmd_buf[cp .. cp + 9], "$3\r\nDEL\r\n");
                cp += 9;
            }
            @memcpy(cmd_buf[cp .. cp + 5], "$4\r\nK");
            cmd_buf[cp + 5] = '0' + @as(u8, @intCast(kid / 100));
            cmd_buf[cp + 6] = '0' + @as(u8, @intCast((kid / 10) % 10));
            cmd_buf[cp + 7] = '0' + @as(u8, @intCast(kid % 10));
            cmd_buf[cp + 8] = '\r';
            cmd_buf[cp + 9] = '\n';
            cp += 10;
            if (op == 0) {
                @memcpy(cmd_buf[cp .. cp + 4], "$5\r\n");
                cmd_buf[cp + 4] = '0' + @as(u8, @intCast(@divTrunc(val, 10000)));
                cmd_buf[cp + 5] = '0' + @as(u8, @intCast(@rem(@divTrunc(val, 1000), 10)));
                cmd_buf[cp + 6] = '0' + @as(u8, @intCast(@rem(@divTrunc(val, 100), 10)));
                cmd_buf[cp + 7] = '0' + @as(u8, @intCast(@rem(@divTrunc(val, 10), 10)));
                cmd_buf[cp + 8] = '0' + @as(u8, @intCast(@rem(val, 10)));
                cmd_buf[cp + 9] = '\r';
                cmd_buf[cp + 10] = '\n';
            }

            var p: usize = 1;
            const argc = cmd_buf[p] - '0';
            p += 4;
            const cmd_len: usize = cmd_buf[p] - '0';
            p += 3;
            const cmd_c0 = cmd_buf[p];
            p += cmd_len + 3;
            const key_len: usize = cmd_buf[p] - '0';
            p += 3;
            var kh: i64 = 2166136261;
            const k_end = p + key_len;
            while (p < k_end) : (p += 1) {
                kh = ((kh ^ @as(i64, cmd_buf[p])) * 16777619) & 2147483647;
            }
            p += 2;
            var pval: i64 = 0;
            if (argc == 3) {
                p += 1;
                var vlen: usize = 0;
                while (cmd_buf[p] != '\r') : (p += 1) {
                    vlen = vlen * 10 + @as(usize, cmd_buf[p] - '0');
                }
                p += 2;
                const vend = p + vlen;
                while (p < vend) : (p += 1) {
                    pval = pval * 10 + @as(i64, cmd_buf[p] - '0');
                }
            }

            var slot: usize = @intCast(kh & 1023);
            var first_tomb: ?usize = null;
            var found: ?usize = null;
            for (0..HT_CAP) |_| {
                const st = ht_state[slot];
                if (st == 0) {
                    break;
                } else if (st == 2) {
                    if (first_tomb == null) first_tomb = slot;
                } else if (ht_key[slot] == kh) {
                    found = slot;
                    break;
                }
                slot = (slot + 1) & 1023;
            }

            var rp: usize = 0;
            if (cmd_c0 == 'S') {
                const dst = found orelse (first_tomb orelse slot);
                if (found == null) {
                    ht_state[dst] = 1;
                    ht_key[dst] = kh;
                }
                ht_val[dst] = pval;
                @memcpy(resp_buf[0..5], "+OK\r\n");
                rp = 5;
            } else if (cmd_c0 == 'G') {
                if (found) |f| {
                    const gv = ht_val[f];
                    resp_buf[0] = '$';
                    var nd: i64 = 1;
                    var tmp_v = if (gv < 0) -gv else gv;
                    while (tmp_v >= 10) {
                        nd += 1;
                        tmp_v = @divTrunc(tmp_v, 10);
                    }
                    const lp = appendIntBytes(&resp_buf, 1, nd);
                    resp_buf[lp] = '\r';
                    resp_buf[lp + 1] = '\n';
                    rp = appendIntBytes(&resp_buf, lp + 2, gv);
                    resp_buf[rp] = '\r';
                    resp_buf[rp + 1] = '\n';
                    rp += 2;
                } else {
                    @memcpy(resp_buf[0..5], "$-1\r\n");
                    rp = 5;
                }
            } else if (cmd_c0 == 'I') {
                const dst = found orelse blk: {
                    const d = first_tomb orelse slot;
                    ht_state[d] = 1;
                    ht_key[d] = kh;
                    ht_val[d] = 0;
                    break :blk d;
                };
                ht_val[dst] += 1;
                resp_buf[0] = ':';
                rp = appendIntBytes(&resp_buf, 1, ht_val[dst]);
                resp_buf[rp] = '\r';
                resp_buf[rp + 1] = '\n';
                rp += 2;
            } else {
                var deleted: u8 = 0;
                if (found) |f| {
                    ht_state[f] = 2;
                    deleted = 1;
                }
                resp_buf[0] = ':';
                resp_buf[1] = '0' + deleted;
                resp_buf[2] = '\r';
                resp_buf[3] = '\n';
                rp = 4;
            }

            var rh: i64 = @intCast(rp);
            for (0..rp) |bi| {
                rh = @rem(rh * 37 + @as(i64, resp_buf[bi]), MOD_V);
            }
            lh = @rem(lh * 131 + rh, MOD_V);
        }
        res_ch.send(io, lh * 128 + tid);
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var job_chs: [N_WORKERS]JobChan = @splat(.{});
    var res_ch: ResChan = .{};

    var th: [N_WORKERS]std.Thread = undefined;
    for (0..N_WORKERS) |w| {
        th[w] = try std.Thread.spawn(.{}, workerFn, .{ &job_chs[w], &res_ch, io });
    }

    for (0..N_BATCHES) |tid| {
        job_chs[tid & 7].send(io, @intCast(tid));
    }
    for (0..N_WORKERS) |w| {
        job_chs[w].send(io, -1);
    }

    var slot_hash: [N_BATCHES]i64 = @splat(0);
    for (0..N_BATCHES) |_| {
        const packed_v = res_ch.recv(io);
        const rtid: usize = @intCast(packed_v & 127);
        slot_hash[rtid] = packed_v >> 7;
    }

    for (0..N_WORKERS) |w| {
        th[w].join();
    }

    var ck: i64 = 0;
    for (0..N_BATCHES) |tid| {
        ck = @rem(ck * 31 + slot_hash[tid], MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ N_BATCHES * N_CMDS, ck });
    try writer.interface.flush();
}
