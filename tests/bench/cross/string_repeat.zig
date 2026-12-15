const std = @import("std");

// Each iteration owns a fresh result, like the other language ports.
pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const seed = "alpha,beta,gamma,delta;omega,phi,chi;lambda,mu,nu";
    const width = seed.len;
    var total: i64 = 0;
    for (0..25000) |i| {
        const n = width * (384 + (i & 1));
        const out = try alloc.alloc(u8, n);
        @memcpy(out[0..width], seed);
        var filled = width;
        while (filled < n) {
            var chunk = n - filled;
            if (chunk > filled) chunk = filled;
            @memcpy(out[filled .. filled + chunk], out[0..chunk]);
            filled += chunk;
        }
        std.mem.doNotOptimizeAway(out.ptr);
        total += @as(i64, @intCast(n)) + @as(i64, out[100]);
        alloc.free(out);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
