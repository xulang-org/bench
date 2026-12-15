const std = @import("std");

const N_WORKERS: usize = 503;
const N_HOPS: i64 = 100_000;

const NodeSlot = struct {
    mu: std.Io.Mutex = .init,
    cv: std.Io.Condition = .init,
    has_msg: bool = false,
    token: i64 = 0,
    id: i64 = 0,
    next_idx: usize = 0,
};

fn ringSend(ring: *[N_WORKERS]NodeSlot, io: std.Io, idx: usize, val: i64) void {
    const s = &ring[idx];
    s.mu.lockUncancelable(io);
    s.token = val;
    s.has_msg = true;
    s.cv.signal(io);
    s.mu.unlock(io);
}

fn ringWorker(ring: *[N_WORKERS]NodeSlot, io: std.Io, idx: usize, winner: *i64) void {
    const me = &ring[idx];
    while (true) {
        me.mu.lockUncancelable(io);
        while (!me.has_msg) {
            me.cv.waitUncancelable(io, &me.mu);
        }
        const v = me.token;
        me.has_msg = false;
        me.mu.unlock(io);

        if (v < 0) {
            if (v < -1) {
                ringSend(ring, io, me.next_idx, v + 1);
            }
            break;
        }
        if (v == 0) {
            winner.* = me.id;
            ringSend(ring, io, me.next_idx, -@as(i64, N_WORKERS - 1));
            break;
        }
        ringSend(ring, io, me.next_idx, v - 1);
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const alloc = init.gpa;

    const ring = try alloc.create([N_WORKERS]NodeSlot);
    defer alloc.destroy(ring);
    for (0..N_WORKERS) |i| {
        ring[i] = .{
            .id = @intCast(i + 1),
            .next_idx = (i + 1) % N_WORKERS,
        };
    }

    var winner: i64 = 0;
    const th = try alloc.alloc(std.Thread, N_WORKERS);
    defer alloc.free(th);

    for (0..N_WORKERS) |i| {
        th[i] = try std.Thread.spawn(.{ .stack_size = 131072 }, ringWorker, .{ ring, io, i, &winner });
    }

    ringSend(ring, io, 0, N_HOPS);

    for (0..N_WORKERS) |i| {
        th[i].join();
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n", .{winner});
    try writer.interface.flush();
}
