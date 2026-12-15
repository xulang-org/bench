const std = @import("std");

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

const Chan = BoundedChan(i64, 64);

fn worker(ch: *Chan, io: std.Io, n: i64) void {
    var i: i64 = 0;
    while (i < n) : (i += 1) {
        ch.send(io, i);
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var ch: Chan = .{};

    const th = try std.Thread.spawn(.{}, worker, .{ &ch, io, 500_000 });

    var s: i64 = 0;
    var i: i64 = 0;
    while (i < 500_000) : (i += 1) {
        s += ch.recv(io);
    }
    th.join();

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
