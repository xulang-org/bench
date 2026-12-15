const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

const SlabArena = struct {
    mem: []i64,
    page_cls: [256]i32,
    page_used: [256]i32,
    page_head: [256]i32,
    page_prev: [256]i32,
    page_next: [256]i32,
    page_in_list: [256]i32,
    cls_head: [6]i32,
    free_stack: [256]i32,
    free_top: usize,
    class_sz: [6]i32,
    page_allocs: i64,
    page_reclaims: i64,

    fn init(alloc: std.mem.Allocator) !SlabArena {
        const mem = try alloc.alloc(i64, 256 * 256);
        @memset(mem, 0);
        var s = SlabArena{
            .mem = mem,
            .page_cls = @splat(-1),
            .page_used = @splat(0),
            .page_head = @splat(-1),
            .page_prev = @splat(-1),
            .page_next = @splat(-1),
            .page_in_list = @splat(0),
            .cls_head = @splat(-1),
            .free_stack = undefined,
            .free_top = 256,
            .class_sz = .{ 2, 4, 8, 16, 32, 64 },
            .page_allocs = 0,
            .page_reclaims = 0,
        };
        var i: usize = 0;
        while (i < 256) : (i += 1) {
            s.free_stack[i] = @intCast(255 - i);
        }
        return s;
    }

    fn deinit(self: *SlabArena, alloc: std.mem.Allocator) void {
        alloc.free(self.mem);
    }

    fn listPush(self: *SlabArena, cls: usize, pg: usize) void {
        const h = self.cls_head[cls];
        self.page_prev[pg] = -1;
        self.page_next[pg] = h;
        if (h != -1) {
            self.page_prev[@intCast(h)] = @intCast(pg);
        }
        self.cls_head[cls] = @intCast(pg);
        self.page_in_list[pg] = 1;
    }

    fn listRemove(self: *SlabArena, cls: usize, pg: usize) void {
        const pr = self.page_prev[pg];
        const nx = self.page_next[pg];
        if (pr != -1) {
            self.page_next[@intCast(pr)] = nx;
        } else {
            self.cls_head[cls] = nx;
        }
        if (nx != -1) {
            self.page_prev[@intCast(nx)] = pr;
        }
        self.page_prev[pg] = -1;
        self.page_next[pg] = -1;
        self.page_in_list[pg] = 0;
    }

    fn slabAlloc(self: *SlabArena, cls: usize) i32 {
        var pg_i = self.cls_head[cls];
        if (pg_i == -1) {
            if (self.free_top == 0) {
                return -1;
            }
            self.free_top -= 1;
            pg_i = self.free_stack[self.free_top];
            const pg: usize = @intCast(pg_i);
            self.page_allocs += 1;
            self.page_cls[pg] = @intCast(cls);
            self.page_used[pg] = 0;
            const sz: usize = @intCast(self.class_sz[cls]);
            const base: usize = pg << 8;
            const cnt: usize = 256 / sz;
            var j: usize = 0;
            while (j < cnt - 1) : (j += 1) {
                self.mem[base + j * sz] = @intCast(base + (j + 1) * sz);
            }
            self.mem[base + (cnt - 1) * sz] = -1;
            self.page_head[pg] = @intCast(base);
            self.listPush(cls, pg);
        }
        const pg: usize = @intCast(pg_i);
        const ptr = self.page_head[pg];
        const nxt_ptr: i32 = @intCast(self.mem[@intCast(ptr)]);
        self.page_head[pg] = nxt_ptr;
        self.page_used[pg] += 1;
        if (nxt_ptr == -1) {
            self.listRemove(cls, pg);
        }
        return ptr;
    }

    fn slabFree(self: *SlabArena, ptr: i32) void {
        const pg: usize = @intCast(ptr >> 8);
        const cls: usize = @intCast(self.page_cls[pg]);
        const was_full = self.page_head[pg] == -1;
        self.mem[@intCast(ptr)] = self.page_head[pg];
        self.page_head[pg] = ptr;
        self.page_used[pg] -= 1;
        if (self.page_used[pg] == 0) {
            if (self.page_in_list[pg] == 1) {
                self.listRemove(cls, pg);
            }
            self.page_cls[pg] = -1;
            self.page_head[pg] = -1;
            self.free_stack[self.free_top] = @intCast(pg);
            self.free_top += 1;
            self.page_reclaims += 1;
        } else if (was_full) {
            self.listPush(cls, pg);
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const live: usize = 1024;
    var s = try SlabArena.init(alloc);
    defer s.deinit(alloc);

    var rng: i64 = 31415926;
    var live_ptr: [live]i32 = @splat(-1);
    var live_cls: [live]usize = @splat(0);

    var alloc_ok: i64 = 0;
    var ck: i64 = 0;
    var op_i: i64 = 0;
    while (op_i < 600000) : (op_i += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const slot: usize = @intCast(rng & 1023);
        if ((op_i & 4095) == 4095) {
            var k: usize = 0;
            while (k < live) : (k += 3) {
                const p = live_ptr[k];
                if (p != -1) {
                    const sz: usize = @intCast(s.class_sz[live_cls[k]]);
                    const pu: usize = @intCast(p);
                    ck = @rem(ck * 31 + s.mem[pu] + s.mem[pu + sz - 1], MOD_V);
                    s.slabFree(p);
                    live_ptr[k] = -1;
                }
            }
        }
        if (live_ptr[slot] != -1) {
            const p = live_ptr[slot];
            const sz: usize = @intCast(s.class_sz[live_cls[slot]]);
            const pu: usize = @intCast(p);
            ck = @rem(ck * 31 + s.mem[pu] + s.mem[pu + sz - 1], MOD_V);
            s.slabFree(p);
            live_ptr[slot] = -1;
        } else {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const r = @rem(rng, 100);
            var cls: usize = 5;
            if (r < 35) {
                cls = 0;
            } else if (r < 60) {
                cls = 1;
            } else if (r < 78) {
                cls = 2;
            } else if (r < 90) {
                cls = 3;
            } else if (r < 97) {
                cls = 4;
            }
            const p = s.slabAlloc(cls);
            if (p >= 0) {
                const sz: usize = @intCast(s.class_sz[cls]);
                const pu: usize = @intCast(p);
                const tag = @rem(op_i * 13 + @as(i64, @intCast(cls)) * 7 + 1, MOD_V);
                s.mem[pu] = tag;
                s.mem[pu + sz - 1] = @rem(tag ^ (@as(i64, p) * 3), MOD_V);
                live_ptr[slot] = p;
                live_cls[slot] = cls;
                alloc_ok += 1;
            }
        }
    }

    var k: usize = 0;
    while (k < live) : (k += 1) {
        const p = live_ptr[k];
        if (p != -1) {
            const sz: usize = @intCast(s.class_sz[live_cls[k]]);
            const pu: usize = @intCast(p);
            ck = @rem(ck * 31 + s.mem[pu] + s.mem[pu + sz - 1], MOD_V);
            s.slabFree(p);
            live_ptr[k] = -1;
        }
    }
    ck = @rem(ck * 37 + s.page_allocs * 17 + s.page_reclaims, MOD_V);

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ alloc_ok, ck });
    try writer.interface.flush();
}
