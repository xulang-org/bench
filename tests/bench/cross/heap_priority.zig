const std = @import("std");

const MinHeap = struct {
    alloc: std.mem.Allocator,
    data: []i64,
    len: usize,

    fn init(alloc: std.mem.Allocator) !MinHeap {
        return .{
            .alloc = alloc,
            .data = try alloc.alloc(i64, 16),
            .len = 0,
        };
    }

    fn deinit(self: *MinHeap) void {
        self.alloc.free(self.data);
    }

    fn push(self: *MinHeap, val: i64) !void {
        if (self.len >= self.data.len) {
            self.data = try self.alloc.realloc(self.data, self.data.len * 2);
        }
        var j = self.len;
        self.len += 1;
        self.data[j] = val;
        while (j > 0) {
            const i = (j - 1) >> 1;
            if (self.data[j] >= self.data[i]) break;
            const tmp = self.data[j];
            self.data[j] = self.data[i];
            self.data[i] = tmp;
            j = i;
        }
    }

    fn pop(self: *MinHeap) i64 {
        const out = self.data[0];
        self.len -= 1;
        if (self.len > 0) {
            self.data[0] = self.data[self.len];
            var root: usize = 0;
            const n = self.len;
            while (true) {
                var child = root * 2 + 1;
                if (child >= n) break;
                if (child + 1 < n and self.data[child + 1] < self.data[child]) {
                    child += 1;
                }
                if (self.data[child] < self.data[root]) {
                    const tmp = self.data[root];
                    self.data[root] = self.data[child];
                    self.data[child] = tmp;
                    root = child;
                } else {
                    break;
                }
            }
        }
        return out;
    }
};

pub fn main(init: std.process.Init) !void {
    var h = try MinHeap.init(init.gpa);
    defer h.deinit();

    var seed: i64 = 123456789;
    var checksum: i64 = 0;

    for (0..200000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        try h.push(seed);
    }

    for (0..100000) |_| {
        const v = h.pop();
        checksum = @rem(checksum * 31 + v, 1_000_000_007);
    }

    for (0..100000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        try h.push(seed);
    }

    while (h.len > 0) {
        const v = h.pop();
        checksum = @rem(checksum * 31 + v, 1_000_000_007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
