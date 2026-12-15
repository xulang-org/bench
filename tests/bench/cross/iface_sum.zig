const std = @import("std");

const A = struct {
    x: i64,
};

const B = struct {
    x: i64,
};

const Src = struct {
    val: *const fn (*const anyopaque) i64,
    p: *const anyopaque,
};

fn valA(p: *const anyopaque) i64 {
    const a: *const A = @ptrCast(@alignCast(p));
    return a.x;
}

fn valB(p: *const anyopaque) i64 {
    const b: *const B = @ptrCast(@alignCast(p));
    return b.x * 2;
}

pub fn main(init: std.process.Init) !void {
    const a = A{ .x = 1 };
    const b = B{ .x = 2 };
    const xs = [2]Src{
        .{ .val = valA, .p = &a },
        .{ .val = valB, .p = &b },
    };

    var s: i64 = 0;
    var i: i64 = 0;
    while (i < 8000000) : (i += 1) {
        const e = &xs[@intCast(i & 1)];
        s += e.val(e.p);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{s});
    try writer.interface.flush();
}
