const std = @import("std");

fn fib(n: i64) i64 {
    if (n == 0) return 0;
    if (n == 1) return 1;
    return fib(n - 1) + fib(n - 2);
}

pub fn main(init: std.process.Init) !void {
    var it = try std.process.Args.Iterator.initAllocator(init.minimal.args, init.gpa);
    defer it.deinit();
    var argc: usize = 0;
    while (it.skip()) argc += 1;
    var n: i64 = 34;
    if (argc > 1000) n -= 1;

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{fib(n)});
    try writer.interface.flush();
}
