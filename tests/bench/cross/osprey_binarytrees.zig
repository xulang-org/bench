// Osprey (MIT): benchmarks/cases/binarytrees; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.
const std = @import("std");

const Tree = struct {
    left: ?*Tree,
    right: ?*Tree,
};

fn make(alloc: std.mem.Allocator, depth: i64) !*Tree {
    const t = try alloc.create(Tree);
    if (depth == 0) {
        t.left = null;
        t.right = null;
    } else {
        t.left = try make(alloc, depth - 1);
        t.right = try make(alloc, depth - 1);
    }
    return t;
}

fn check(t: ?*const Tree) i64 {
    const node = t orelse return 0;
    return 1 + check(node.left) + check(node.right);
}

fn destroy(alloc: std.mem.Allocator, t: ?*Tree) void {
    const node = t orelse return;
    destroy(alloc, node.left);
    destroy(alloc, node.right);
    alloc.destroy(node);
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var result: i64 = 0;
    var i: i64 = 0;
    while (i < 1200) : (i += 1) {
        const tree = try make(alloc, 13);
        result += check(tree);
        destroy(alloc, tree);
    }
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
