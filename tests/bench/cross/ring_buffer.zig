const std = @import("std");

const Deque = struct {
    buf: []i64,
    cap: usize,
    head: usize,
    tail: usize,
    count: usize,
    mask: usize,

    fn init(gpa: std.mem.Allocator) !Deque {
        const cap: usize = 16;
        const buf = try gpa.alloc(i64, cap);
        @memset(buf, 0);
        return .{
            .buf = buf,
            .cap = cap,
            .head = 0,
            .tail = 0,
            .count = 0,
            .mask = cap - 1,
        };
    }

    fn deinit(self: *Deque, gpa: std.mem.Allocator) void {
        gpa.free(self.buf);
    }

    fn grow(self: *Deque, gpa: std.mem.Allocator) !void {
        const old_mask = self.mask;
        const new_cap = self.cap * 2;
        const new_buf = try gpa.alloc(i64, new_cap);
        @memset(new_buf, 0);
        for (0..self.count) |j| {
            new_buf[j] = self.buf[(self.head + j) & old_mask];
        }
        gpa.free(self.buf);
        self.buf = new_buf;
        self.cap = new_cap;
        self.mask = new_cap - 1;
        self.head = 0;
        self.tail = self.count;
    }

    fn pushBack(self: *Deque, gpa: std.mem.Allocator, val: i64) !void {
        if (self.count == self.cap) {
            try self.grow(gpa);
        }
        self.buf[self.tail] = val;
        self.tail = (self.tail + 1) & self.mask;
        self.count += 1;
    }

    fn pushFront(self: *Deque, gpa: std.mem.Allocator, val: i64) !void {
        if (self.count == self.cap) {
            try self.grow(gpa);
        }
        self.head = (self.head -% 1) & self.mask;
        self.buf[self.head] = val;
        self.count += 1;
    }

    fn popFront(self: *Deque) i64 {
        if (self.count == 0) return 0;
        const val = self.buf[self.head];
        self.head = (self.head + 1) & self.mask;
        self.count -= 1;
        return val;
    }

    fn popBack(self: *Deque) i64 {
        if (self.count == 0) return 0;
        self.tail = (self.tail -% 1) & self.mask;
        const val = self.buf[self.tail];
        self.count -= 1;
        return val;
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    var q = try Deque.init(gpa);
    defer q.deinit(gpa);

    var seed: i64 = 123456789;
    var checksum: i64 = 0;

    for (0..5000000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        const op = @rem(seed, 4);
        if (op == 0) {
            try q.pushBack(gpa, seed);
        } else if (op == 1) {
            try q.pushFront(gpa, seed);
        } else if (op == 2) {
            const v = q.popFront();
            checksum = @rem(checksum * 33 + v, 1000000007);
        } else {
            const v = q.popBack();
            checksum = @rem(checksum * 33 + v, 1000000007);
        }
    }

    while (q.count > 0) {
        const v = q.popFront();
        checksum = @rem(checksum * 33 + v, 1000000007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
