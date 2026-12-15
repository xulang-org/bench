const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

const BPlusTree = struct {
    alloc: std.mem.Allocator,
    is_leaf: []i64,
    nkeys: []i64,
    next_leaf: []i64,
    keys: []i64,
    vals: []i64,
    children: []i64,
    len: usize,
    cap: usize,
    path_node: [16]usize,
    path_idx: [16]usize,
    root: usize,

    fn init(alloc: std.mem.Allocator) !BPlusTree {
        const cap: usize = 256;
        var t = BPlusTree{
            .alloc = alloc,
            .is_leaf = try alloc.alloc(i64, cap),
            .nkeys = try alloc.alloc(i64, cap),
            .next_leaf = try alloc.alloc(i64, cap),
            .keys = try alloc.alloc(i64, cap * 32),
            .vals = try alloc.alloc(i64, cap * 32),
            .children = try alloc.alloc(i64, cap * 33),
            .len = 0,
            .cap = cap,
            .path_node = @splat(0),
            .path_idx = @splat(0),
            .root = 0,
        };
        t.root = try t.allocNode(1);
        return t;
    }

    fn deinit(self: *BPlusTree) void {
        self.alloc.free(self.is_leaf);
        self.alloc.free(self.nkeys);
        self.alloc.free(self.next_leaf);
        self.alloc.free(self.keys);
        self.alloc.free(self.vals);
        self.alloc.free(self.children);
    }

    fn ensureNodeCap(self: *BPlusTree) !void {
        if (self.len < self.cap) return;
        const ncap = self.cap * 2;
        self.is_leaf = try self.alloc.realloc(self.is_leaf, ncap);
        self.nkeys = try self.alloc.realloc(self.nkeys, ncap);
        self.next_leaf = try self.alloc.realloc(self.next_leaf, ncap);
        self.keys = try self.alloc.realloc(self.keys, ncap * 32);
        self.vals = try self.alloc.realloc(self.vals, ncap * 32);
        self.children = try self.alloc.realloc(self.children, ncap * 33);
        self.cap = ncap;
    }

    fn allocNode(self: *BPlusTree, leaf: i64) !usize {
        try self.ensureNodeCap();
        const u = self.len;
        self.len += 1;
        self.is_leaf[u] = leaf;
        self.nkeys[u] = 0;
        self.next_leaf[u] = -1;
        const base = u * 32;
        const cbase = u * 33;
        for (0..32) |j| {
            self.keys[base + j] = 0;
            self.vals[base + j] = 0;
        }
        for (0..33) |c| {
            self.children[cbase + c] = -1;
        }
        return u;
    }

    fn descendLeaf(self: *const BPlusTree, k: i64) usize {
        var u = self.root;
        while (self.is_leaf[u] == 0) {
            const base = u * 32;
            var lo: usize = 0;
            var hi: usize = @intCast(self.nkeys[u]);
            while (lo < hi) {
                const mid = (lo + hi) >> 1;
                if (self.keys[base + mid] <= k) {
                    lo = mid + 1;
                } else {
                    hi = mid;
                }
            }
            u = @intCast(self.children[u * 33 + lo]);
        }
        return u;
    }

    fn insert(self: *BPlusTree, k: i64, v: i64) !void {
        var u = self.root;
        var depth: usize = 0;
        while (self.is_leaf[u] == 0) {
            const base = u * 32;
            var lo: usize = 0;
            var hi: usize = @intCast(self.nkeys[u]);
            while (lo < hi) {
                const mid = (lo + hi) >> 1;
                if (self.keys[base + mid] <= k) {
                    lo = mid + 1;
                } else {
                    hi = mid;
                }
            }
            self.path_node[depth] = u;
            self.path_idx[depth] = lo;
            depth += 1;
            u = @intCast(self.children[u * 33 + lo]);
        }

        var base = u * 32;
        var n: usize = @intCast(self.nkeys[u]);
        var lo: usize = 0;
        var hi: usize = n;
        while (lo < hi) {
            const mid = (lo + hi) >> 1;
            if (self.keys[base + mid] < k) {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        if (lo < n and self.keys[base + lo] == k) {
            self.vals[base + lo] = v;
            return;
        }
        var j = n;
        while (j > lo) : (j -= 1) {
            self.keys[base + j] = self.keys[base + j - 1];
            self.vals[base + j] = self.vals[base + j - 1];
        }
        self.keys[base + lo] = k;
        self.vals[base + lo] = v;
        n += 1;
        self.nkeys[u] = @intCast(n);
        if (n < 32) return;

        const r = try self.allocNode(1);
        base = u * 32;
        const rbase = r * 32;
        for (0..16) |idx| {
            self.keys[rbase + idx] = self.keys[base + 16 + idx];
            self.vals[rbase + idx] = self.vals[base + 16 + idx];
        }
        self.nkeys[u] = 16;
        self.nkeys[r] = 16;
        self.next_leaf[r] = self.next_leaf[u];
        self.next_leaf[u] = @intCast(r);
        var up_key = self.keys[rbase];
        var up_right: i64 = @intCast(r);

        var d = depth;
        while (d > 0) {
            d -= 1;
            const p = self.path_node[d];
            const ins = self.path_idx[d];
            var pbase = p * 32;
            var pcbase = p * 33;
            var pn: usize = @intCast(self.nkeys[p]);
            var k_idx = pn;
            while (k_idx > ins) : (k_idx -= 1) {
                self.keys[pbase + k_idx] = self.keys[pbase + k_idx - 1];
                self.children[pcbase + k_idx + 1] = self.children[pcbase + k_idx];
            }
            self.keys[pbase + ins] = up_key;
            self.children[pcbase + ins + 1] = up_right;
            pn += 1;
            self.nkeys[p] = @intCast(pn);
            if (pn < 32) return;

            const nr = try self.allocNode(0);
            pbase = p * 32;
            pcbase = p * 33;
            const nrbase = nr * 32;
            const nrcbase = nr * 33;
            const mid_key = self.keys[pbase + 16];
            for (0..15) |m| {
                self.keys[nrbase + m] = self.keys[pbase + 17 + m];
            }
            for (0..16) |c| {
                self.children[nrcbase + c] = self.children[pcbase + 17 + c];
            }
            self.nkeys[p] = 16;
            self.nkeys[nr] = 15;
            up_key = mid_key;
            up_right = @intCast(nr);
        }

        const new_root = try self.allocNode(0);
        self.keys[new_root * 32] = up_key;
        self.children[new_root * 33] = @intCast(self.root);
        self.children[new_root * 33 + 1] = up_right;
        self.nkeys[new_root] = 1;
        self.root = new_root;
    }

    fn lookup(self: *const BPlusTree, k: i64) i64 {
        const u = self.descendLeaf(k);
        const base = u * 32;
        const n: usize = @intCast(self.nkeys[u]);
        var lo: usize = 0;
        var hi: usize = n;
        while (lo < hi) {
            const mid = (lo + hi) >> 1;
            if (self.keys[base + mid] < k) {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        if (lo < n and self.keys[base + lo] == k) {
            return self.vals[base + lo];
        }
        return -1;
    }
};

pub fn main(init: std.process.Init) !void {
    var t = try BPlusTree.init(init.gpa);
    defer t.deinit();

    var rng: i64 = 123456789;
    var i: i64 = 0;
    while (i < 80000) : (i += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const k = @rem(rng, 1_000_000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const v = @rem(i * 17 + (rng & 1023), 1_000_000);
        try t.insert(k, v);
    }

    var hits: i64 = 0;
    var ck: i64 = 0;
    for (0..120000) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const k = @rem(rng, 1_000_000);
        const v = t.lookup(k);
        if (v >= 0) {
            hits += 1;
            ck = @rem(ck * 31 + v, MOD_V);
        }
    }

    var rcnt: i64 = 0;
    for (0..2000) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const lo_k = @rem(rng, 999_000);
        const hi_k = lo_k + 1000;
        var u_signed: i64 = @intCast(t.descendLeaf(lo_k));
        const base0 = @as(usize, @intCast(u_signed)) * 32;
        const n0: usize = @intCast(t.nkeys[@intCast(u_signed)]);
        var lo: usize = 0;
        var hi: usize = n0;
        while (lo < hi) {
            const mid = (lo + hi) >> 1;
            if (t.keys[base0 + mid] < lo_k) {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        var cnt: i64 = 0;
        var s: i64 = 0;
        var idx: usize = lo;
        while (u_signed != -1) {
            const uu: usize = @intCast(u_signed);
            const base = uu * 32;
            const n: usize = @intCast(t.nkeys[uu]);
            var done = false;
            var j = idx;
            while (j < n) : (j += 1) {
                if (t.keys[base + j] > hi_k) {
                    done = true;
                    break;
                }
                cnt += 1;
                s = @rem(s + t.vals[base + j], MOD_V);
            }
            if (done) break;
            u_signed = t.next_leaf[uu];
            idx = 0;
        }
        rcnt += cnt;
        ck = @rem(ck * 37 + s + cnt, MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hits + rcnt, ck });
    try writer.interface.flush();
}
