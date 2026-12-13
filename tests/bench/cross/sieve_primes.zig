const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const n: usize = 2_000_000;
    const is_prime = try alloc.alloc(i64, n + 1);
    defer alloc.free(is_prime);
    @memset(is_prime, 1);
    is_prime[0] = 0;
    is_prime[1] = 0;

    var p: usize = 2;
    while (p * p <= n) : (p += 1) {
        if (is_prime[p] == 1) {
            var j: usize = p * p;
            while (j <= n) : (j += p) {
                is_prime[j] = 0;
            }
        }
    }

    var count: i64 = 0;
    var total: i64 = 0;
    var k: usize = 2;
    while (k <= n) : (k += 1) {
        if (is_prime[k] == 1) {
            count += 1;
            total += @intCast(k);
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ count, total });
    try writer.interface.flush();
}
