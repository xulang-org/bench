const std = @import("std");

const BloomFilter = struct {
    bits: []u64,
    mask: u64,

    fn init(alloc: std.mem.Allocator, num_bits: u64) !BloomFilter {
        const words: usize = @intCast(num_bits / 64);
        const bits = try alloc.alloc(u64, words);
        @memset(bits, 0);
        return .{
            .bits = bits,
            .mask = num_bits - 1,
        };
    }

    fn deinit(self: *BloomFilter, alloc: std.mem.Allocator) void {
        alloc.free(self.bits);
    }

    fn add(self: *BloomFilter, val: i64) void {
        const h1 = (val * 1103515245 + 12345) & 2147483647;
        const h2 = (val * 1664525 + 1013904223) & 2147483647;
        var i: i64 = 0;
        while (i < 4) : (i += 1) {
            const bit: u64 = @as(u64, @intCast(h1 + i * h2)) & self.mask;
            self.bits[@intCast(bit >> 6)] |= (@as(u64, 1) << @intCast(bit & 63));
        }
    }

    fn contains(self: *const BloomFilter, val: i64) bool {
        const h1 = (val * 1103515245 + 12345) & 2147483647;
        const h2 = (val * 1664525 + 1013904223) & 2147483647;
        var i: i64 = 0;
        while (i < 4) : (i += 1) {
            const bit: u64 = @as(u64, @intCast(h1 + i * h2)) & self.mask;
            if ((self.bits[@intCast(bit >> 6)] & (@as(u64, 1) << @intCast(bit & 63))) == 0) {
                return false;
            }
        }
        return true;
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var bf = try BloomFilter.init(alloc, 1048576);
    defer bf.deinit(alloc);

    var seed: i64 = 123456789;
    for (0..200_000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        bf.add(seed);
    }

    var checksum: i64 = 0;
    for (0..2_000_000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        if (bf.contains(seed)) {
            checksum = @rem(checksum * 31 + seed, 1_000_000_007);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
