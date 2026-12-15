const std = @import("std");

const MOD_V: i64 = 1000000007;
const N_WORKERS: usize = 8;
const N_TASKS: usize = 64;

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

fn worker(rx: *JobChan, res_tx: *ResChan, io: std.Io) void {
    var hist: [256]i64 = undefined;
    while (true) {
        const tid = rx.recv(io);
        if (tid < 0) return;

        @memset(&hist, 0);
        var rng: i64 = (tid + 1) * 1000003 + 98765;
        for (0..131072) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const bkt: usize = @intCast((rng >> 8) & 255);
            const val: i64 = 1 + ((rng >> 16) & 1023);
            hist[bkt] += val;
        }
        var lh: i64 = tid + 1;
        for (0..256) |b| {
            lh = @rem(lh * 131 + hist[b], MOD_V);
        }
        res_tx.send(io, lh * 128 + tid);
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var job_chs: [N_WORKERS]JobChan = @splat(.{});
    var res_ch: ResChan = .{};

    var handles: [N_WORKERS]std.Thread = undefined;
    for (0..N_WORKERS) |w| {
        handles[w] = try std.Thread.spawn(.{}, worker, .{ &job_chs[w], &res_ch, io });
    }

    for (0..N_TASKS) |tid| {
        job_chs[tid & 7].send(io, @intCast(tid));
    }
    for (0..N_WORKERS) |w| {
        job_chs[w].send(io, -1);
    }

    var slot_hash: [N_TASKS]i64 = @splat(0);
    for (0..N_TASKS) |_| {
        const packed_v = res_ch.recv(io);
        const rtid: usize = @intCast(packed_v & 127);
        const rlh = packed_v >> 7;
        slot_hash[rtid] = rlh;
    }

    for (0..N_WORKERS) |w| {
        handles[w].join();
    }

    var ck: i64 = 0;
    for (0..N_TASKS) |tid| {
        ck = @rem(ck * 31 + slot_hash[tid], MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ N_TASKS * 131072, ck });
    try writer.interface.flush();
}
