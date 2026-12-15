const std = @import("std");

const Pair = struct {
    l: i64,
    r: i64,
};

const Treap = struct {
    key: []i64,
    pri: []i64,
    left: []i64,
    right: []i64,
    len: usize,
    free_head: i64,
    root: i64,
    size: i64,
    alloc: std.mem.Allocator,

    fn init(alloc: std.mem.Allocator) !Treap {
        const cap: usize = 32768;
        const key = try alloc.alloc(i64, cap);
        errdefer alloc.free(key);
        const pri = try alloc.alloc(i64, cap);
        errdefer alloc.free(pri);
        const left = try alloc.alloc(i64, cap);
        errdefer alloc.free(left);
        const right = try alloc.alloc(i64, cap);
        return .{
            .key = key,
            .pri = pri,
            .left = left,
            .right = right,
            .len = 0,
            .free_head = -1,
            .root = -1,
            .size = 0,
            .alloc = alloc,
        };
    }

    fn deinit(self: *Treap) void {
        self.alloc.free(self.key);
        self.alloc.free(self.pri);
        self.alloc.free(self.left);
        self.alloc.free(self.right);
    }

    fn allocNode(self: *Treap, k: i64, p: i64) !i64 {
        if (self.free_head != -1) {
            const idx_i = self.free_head;
            const idx: usize = @intCast(idx_i);
            self.free_head = self.left[idx];
            self.key[idx] = k;
            self.pri[idx] = p;
            self.left[idx] = -1;
            self.right[idx] = -1;
            return idx_i;
        }
        if (self.len == self.key.len) {
            const new_cap = self.key.len * 2;
            self.key = try self.alloc.realloc(self.key, new_cap);
            self.pri = try self.alloc.realloc(self.pri, new_cap);
            self.left = try self.alloc.realloc(self.left, new_cap);
            self.right = try self.alloc.realloc(self.right, new_cap);
        }
        const idx = self.len;
        self.len += 1;
        self.key[idx] = k;
        self.pri[idx] = p;
        self.left[idx] = -1;
        self.right[idx] = -1;
        return @intCast(idx);
    }

    fn freeNode(self: *Treap, idx_i: i64) void {
        const idx: usize = @intCast(idx_i);
        self.left[idx] = self.free_head;
        self.right[idx] = -1;
        self.free_head = idx_i;
    }

    fn split(self: *Treap, u: i64, k: i64) Pair {
        if (u == -1) {
            return .{ .l = -1, .r = -1 };
        }
        const uu: usize = @intCast(u);
        if (self.key[uu] < k) {
            const p = self.split(self.right[uu], k);
            self.right[uu] = p.l;
            return .{ .l = u, .r = p.r };
        }
        const p = self.split(self.left[uu], k);
        self.left[uu] = p.r;
        return .{ .l = p.l, .r = u };
    }

    fn merge(self: *Treap, a: i64, b: i64) i64 {
        if (a == -1) return b;
        if (b == -1) return a;
        const au: usize = @intCast(a);
        const bu: usize = @intCast(b);
        if (self.pri[au] > self.pri[bu]) {
            self.right[au] = self.merge(self.right[au], b);
            return a;
        }
        self.left[bu] = self.merge(a, self.left[bu]);
        return b;
    }

    fn contains(self: *const Treap, k: i64) bool {
        var u = self.root;
        while (u != -1) {
            const uu: usize = @intCast(u);
            const ku = self.key[uu];
            if (k == ku) return true;
            u = if (k < ku) self.left[uu] else self.right[uu];
        }
        return false;
    }

    fn insert(self: *Treap, k: i64, p: i64) !void {
        if (self.contains(k)) return;
        const n = try self.allocNode(k, p);
        const sp = self.split(self.root, k);
        self.root = self.merge(self.merge(sp.l, n), sp.r);
        self.size += 1;
    }

    fn erase(self: *Treap, k: i64) void {
        const sp1 = self.split(self.root, k);
        const sp2 = self.split(sp1.r, k + 1);
        if (sp2.l != -1) {
            self.freeNode(sp2.l);
            self.size -= 1;
        }
        self.root = self.merge(sp1.l, sp2.r);
    }
};

pub fn main(init: std.process.Init) !void {
    var tr = try Treap.init(init.gpa);
    defer tr.deinit();

    var rng: i64 = 123456789;
    var hits: i64 = 0;
    var ck: i64 = 0;
    var step: i64 = 0;
    while (step < 120000) : (step += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const op = @rem(rng, 10);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const k = @rem(rng, 40000);
        if (op < 4) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            try tr.insert(k, rng);
        } else if (op < 6) {
            tr.erase(k);
        } else {
            if (tr.contains(k)) {
                hits += 1;
                ck = @rem(ck * 131 + k + 1, 1000000007);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n{d}\n", .{ hits, ck, tr.size });
    try writer.interface.flush();
}
