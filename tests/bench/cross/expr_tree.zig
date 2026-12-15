const std = @import("std");

const Expr = struct {
    tag: i64,
    value: i64,
    left: ?*Expr,
    right: ?*Expr,
};

fn hashAt(seed: i64, idx: i64) i64 {
    return @rem(@rem((seed + idx) * 16807, 2147483647) * 16807, 2147483647);
}

fn build(alloc: std.mem.Allocator, seed: i64, idx: i64, depth: i64) !*Expr {
    const e = try alloc.create(Expr);
    errdefer alloc.destroy(e);
    if (depth == 0) {
        e.* = .{
            .tag = 0,
            .value = @rem(hashAt(seed, idx), 1000),
            .left = null,
            .right = null,
        };
    } else {
        const left = try build(alloc, seed, idx * 2 + 1, depth - 1);
        errdefer destroy(alloc, left);
        const right = try build(alloc, seed, idx * 2 + 2, depth - 1);
        e.* = .{
            .tag = 1 + @rem(hashAt(seed, idx), 2),
            .value = 0,
            .left = left,
            .right = right,
        };
    }
    return e;
}

fn eval(e: *const Expr) i64 {
    if (e.tag == 0) return e.value;
    const left = eval(e.left.?);
    const right = eval(e.right.?);
    if (e.tag == 1) return @rem(left + right, 1_000_000_007);
    return @rem(left * right, 1_000_000_007);
}

fn destroy(alloc: std.mem.Allocator, e: *Expr) void {
    if (e.tag != 0) {
        destroy(alloc, e.left.?);
        destroy(alloc, e.right.?);
    }
    alloc.destroy(e);
}

pub fn main(init: std.process.Init) !void {
    var total: i64 = 0;
    var t: i64 = 0;
    while (t < 10) : (t += 1) {
        const expr = try build(init.gpa, 1 + t * 7, 1, 14);
        defer destroy(init.gpa, expr);
        total = @rem(total + eval(expr), 1_000_000_007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
