const std = @import("std");

const MOD_V: i64 = 1000000007;
const N_WORKERS: usize = 8;
const N_CHUNKS: usize = 64;
const N_ST: usize = 128;
const ROWS: usize = 49152;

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

fn workerFn(rx: *JobChan, res_ch: *ResChan, io: std.Io) void {
    var st_min: [N_ST]i64 = undefined;
    var st_max: [N_ST]i64 = undefined;
    var st_sum: [N_ST]i64 = undefined;
    var st_cnt: [N_ST]i64 = undefined;
    var line: [16]u8 = undefined;

    while (true) {
        const tid = rx.recv(io);
        if (tid < 0) break;

        for (0..N_ST) |s| {
            st_min[s] = 99999;
            st_max[s] = -99999;
            st_sum[s] = 0;
            st_cnt[s] = 0;
        }

        var rng: i64 = (tid + 1) * 1000003 + 77777;
        for (0..ROWS) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const sid: usize = @intCast((rng >> 8) & 127);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const t_val: i64 = @rem(rng, 999) - 499;

            line[0] = 'S';
            line[1] = '0' + @as(u8, @intCast(sid / 100));
            line[2] = '0' + @as(u8, @intCast((sid / 10) % 10));
            line[3] = '0' + @as(u8, @intCast(sid % 10));
            line[4] = ';';
            var slen: usize = 5;
            var tv = t_val;
            if (t_val < 0) {
                line[slen] = '-';
                slen += 1;
                tv = -t_val;
            }
            const whole = @divTrunc(tv, 10);
            const frac = @rem(tv, 10);
            if (whole >= 10) {
                line[slen] = '0' + @as(u8, @intCast(@divTrunc(whole, 10)));
                slen += 1;
            }
            line[slen] = '0' + @as(u8, @intCast(@rem(whole, 10)));
            line[slen + 1] = '.';
            line[slen + 2] = '0' + @as(u8, @intCast(frac));
            line[slen + 3] = '\n';

            var pos: usize = 1;
            var psid: usize = 0;
            while (line[pos] != ';') : (pos += 1) {
                psid = psid * 10 + @as(usize, line[pos] - '0');
            }
            pos += 1;
            var neg = false;
            if (line[pos] == '-') {
                neg = true;
                pos += 1;
            }
            var ptemp: i64 = 0;
            while (line[pos] != '\n') : (pos += 1) {
                const b = line[pos];
                if (b != '.') {
                    ptemp = ptemp * 10 + @as(i64, b - '0');
                }
            }
            if (neg) ptemp = -ptemp;

            if (ptemp < st_min[psid]) st_min[psid] = ptemp;
            if (ptemp > st_max[psid]) st_max[psid] = ptemp;
            st_sum[psid] += ptemp;
            st_cnt[psid] += 1;
        }

        var lh: i64 = tid + 1;
        for (0..N_ST) |s| {
            if (st_cnt[s] > 0) {
                const mn_m = @rem(@rem(st_min[s], MOD_V) + MOD_V, MOD_V);
                const sm_m = @rem(@rem(st_sum[s], MOD_V) + MOD_V, MOD_V);
                const mx_m = @rem(@rem(st_max[s], MOD_V) + MOD_V, MOD_V);
                lh = @rem(lh * 131 + mn_m + sm_m * 3 + mx_m * 7 + st_cnt[s] * 13, MOD_V);
            }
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

    for (0..N_CHUNKS) |tid| {
        job_chs[tid & 7].send(io, @intCast(tid));
    }
    for (0..N_WORKERS) |w| {
        job_chs[w].send(io, -1);
    }

    var slot_hash: [N_CHUNKS]i64 = @splat(0);
    for (0..N_CHUNKS) |_| {
        const packed_v = res_ch.recv(io);
        const rtid: usize = @intCast(packed_v & 127);
        slot_hash[rtid] = packed_v >> 7;
    }

    for (0..N_WORKERS) |w| {
        th[w].join();
    }

    var ck: i64 = 0;
    for (0..N_CHUNKS) |tid| {
        ck = @rem(ck * 31 + slot_hash[tid], MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ N_CHUNKS * ROWS, ck });
    try writer.interface.flush();
}
