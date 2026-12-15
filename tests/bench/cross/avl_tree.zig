const std = @import("std");

const AVL = struct {
    keys: []i64,
    vals: []i64,
    heights: []i32,
    lefts: []i32,
    rights: []i32,
    count: usize,
    root: i32,

    inline fn h(t: *const AVL, idx: i32) i32 {
        return if (idx == -1) 0 else t.heights[@intCast(idx)];
    }

    inline fn upd(t: *AVL, idx: i32) void {
        const ui: usize = @intCast(idx);
        const hl = t.h(t.lefts[ui]);
        const hr = t.h(t.rights[ui]);
        t.heights[ui] = 1 + @max(hl, hr);
    }

    inline fn bf(t: *const AVL, idx: i32) i32 {
        const ui: usize = @intCast(idx);
        return t.h(t.lefts[ui]) - t.h(t.rights[ui]);
    }

    fn rotR(t: *AVL, y: i32) i32 {
        const uy: usize = @intCast(y);
        const x = t.lefts[uy];
        const ux: usize = @intCast(x);
        const t2 = t.rights[ux];
        t.rights[ux] = y;
        t.lefts[uy] = t2;
        t.upd(y);
        t.upd(x);
        return x;
    }

    fn rotL(t: *AVL, x: i32) i32 {
        const ux: usize = @intCast(x);
        const y = t.rights[ux];
        const uy: usize = @intCast(y);
        const t2 = t.lefts[uy];
        t.lefts[uy] = x;
        t.rights[ux] = t2;
        t.upd(x);
        t.upd(y);
        return y;
    }

    fn insert(t: *AVL, idx: i32, key: i64, val: i64) i32 {
        if (idx == -1) {
            const nid = t.count;
            t.count += 1;
            t.keys[nid] = key;
            t.vals[nid] = val;
            t.heights[nid] = 1;
            t.lefts[nid] = -1;
            t.rights[nid] = -1;
            return @intCast(nid);
        }
        const ui: usize = @intCast(idx);
        if (key < t.keys[ui]) {
            t.lefts[ui] = t.insert(t.lefts[ui], key, val);
        } else if (key > t.keys[ui]) {
            t.rights[ui] = t.insert(t.rights[ui], key, val);
        } else {
            t.vals[ui] = val;
            return idx;
        }
        t.upd(idx);
        const b = t.bf(idx);
        if (b > 1 and key < t.keys[@intCast(t.lefts[ui])]) {
            return t.rotR(idx);
        }
        if (b < -1 and key > t.keys[@intCast(t.rights[ui])]) {
            return t.rotL(idx);
        }
        if (b > 1 and key > t.keys[@intCast(t.lefts[ui])]) {
            t.lefts[ui] = t.rotL(t.lefts[ui]);
            return t.rotR(idx);
        }
        if (b < -1 and key < t.keys[@intCast(t.rights[ui])]) {
            t.rights[ui] = t.rotR(t.rights[ui]);
            return t.rotL(idx);
        }
        return idx;
    }

    fn search(t: *const AVL, key: i64) i64 {
        var cur = t.root;
        while (cur != -1) {
            const uc: usize = @intCast(cur);
            const k = t.keys[uc];
            if (key == k) return t.vals[uc];
            if (key < k) cur = t.lefts[uc] else cur = t.rights[uc];
        }
        return 0;
    }
};

pub fn main(init: std.process.Init) !void {
    const cap: usize = 100000;
    var t = AVL{
        .keys = try init.gpa.alloc(i64, cap),
        .vals = try init.gpa.alloc(i64, cap),
        .heights = try init.gpa.alloc(i32, cap),
        .lefts = try init.gpa.alloc(i32, cap),
        .rights = try init.gpa.alloc(i32, cap),
        .count = 0,
        .root = -1,
    };
    defer init.gpa.free(t.keys);
    defer init.gpa.free(t.vals);
    defer init.gpa.free(t.heights);
    defer init.gpa.free(t.lefts);
    defer init.gpa.free(t.rights);

    var seed: i64 = 123456789;
    for (0..80000) |i| {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        const k = @rem(seed, 200000);
        const v = (@as(i64, @intCast(i)) * 3 + 7) & 0x7fffffff;
        t.root = t.insert(t.root, k, v);
    }

    var checksum: i64 = 0;
    for (0..300000) |_| {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        const k = @rem(seed, 200000);
        const val = t.search(k);
        checksum = @rem(checksum * 31 + val, 1000000007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
