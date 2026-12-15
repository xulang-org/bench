const std = @import("std");

fn add(a: i64, b: i64) i64 {
    return a + b;
}

fn sub(a: i64, b: i64) i64 {
    return a - b;
}

fn fib(n: i64) i64 {
    if (n == 0) return 0;
    if (n == 1) return 1;
    return add(fib(sub(n, 1)), fib(sub(n, 2)));
}

pub fn main(init: std.process.Init) !void {
    const result = fib(35);

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
