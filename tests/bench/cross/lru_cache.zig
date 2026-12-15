const std = @import("std");

const Node = struct {
    key: i64,
    val: i64,
    prev: i32,
    next: i32,
};

const LRU = struct {
    nodes: []Node,
    table: []i32,
    head: i32,
    tail: i32,
    cap: i32,
    count: i32,

    fn init(alloc: std.mem.Allocator, cap: usize, table_size: usize) !LRU {
        const nodes = try alloc.alloc(Node, cap);
        errdefer alloc.free(nodes);
        for (nodes) |*n| {
            n.* = .{ .key = -1, .val = 0, .prev = -1, .next = -1 };
        }
        const table = try alloc.alloc(i32, table_size);
        @memset(table, -1);
        return .{
            .nodes = nodes,
            .table = table,
            .head = -1,
            .tail = -1,
            .cap = @intCast(cap),
            .count = 0,
        };
    }

    fn deinit(self: *LRU, alloc: std.mem.Allocator) void {
        alloc.free(self.nodes);
        alloc.free(self.table);
    }

    fn remove(self: *LRU, idx: i32) void {
        const uidx: usize = @intCast(idx);
        const p = self.nodes[uidx].prev;
        const n = self.nodes[uidx].next;
        if (p >= 0) {
            self.nodes[@intCast(p)].next = n;
        } else {
            self.head = n;
        }
        if (n >= 0) {
            self.nodes[@intCast(n)].prev = p;
        } else {
            self.tail = p;
        }
    }

    fn pushFront(self: *LRU, idx: i32) void {
        const uidx: usize = @intCast(idx);
        self.nodes[uidx].prev = -1;
        self.nodes[uidx].next = self.head;
        if (self.head >= 0) {
            self.nodes[@intCast(self.head)].prev = idx;
        }
        self.head = idx;
        if (self.tail < 0) {
            self.tail = idx;
        }
    }

    fn put(self: *LRU, key: i64, val: i64) i64 {
        const ukey: usize = @intCast(key);
        const old_idx = self.table[ukey];
        if (old_idx >= 0) {
            self.nodes[@intCast(old_idx)].val = val;
            self.remove(old_idx);
            self.pushFront(old_idx);
            return val;
        }
        var idx: i32 = undefined;
        if (self.count < self.cap) {
            idx = self.count;
            self.count += 1;
        } else {
            idx = self.tail;
            const old_key = self.nodes[@intCast(idx)].key;
            self.table[@intCast(old_key)] = -1;
            self.remove(idx);
        }
        const uidx: usize = @intCast(idx);
        self.nodes[uidx].key = key;
        self.nodes[uidx].val = val;
        self.table[ukey] = idx;
        self.pushFront(idx);
        return val;
    }

    fn get(self: *LRU, key: i64) i64 {
        const idx = self.table[@intCast(key)];
        if (idx < 0) return -1;
        self.remove(idx);
        self.pushFront(idx);
        return self.nodes[@intCast(idx)].val;
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var lru = try LRU.init(alloc, 1000, 3000);
    defer lru.deinit(alloc);

    var seed: i64 = 123456789;
    var checksum: i64 = 0;

    for (0..2_500_000) |_| {
        seed = @rem(seed * 1664525 + 1013904223, 2147483647);
        const key = @rem(seed, 3000);
        const val = @rem(seed, 1_000_000);
        if ((seed & 1) == 0) {
            const res = lru.put(key, val);
            checksum = @rem(checksum * 33 + res, 1_000_000_007);
        } else {
            const res = lru.get(key);
            checksum = @rem(checksum * 33 + res, 1_000_000_007);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{checksum});
    try writer.interface.flush();
}
