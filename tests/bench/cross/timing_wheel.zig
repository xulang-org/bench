const std = @import("std");

const MOD_V: i64 = 1000000007;
const MAX_NODES: usize = 131072;

const Wheel = struct {
    t_exp: []i64,
    t_per: []i64,
    t_rep: []i32,
    t_pay: []i64,
    t_st: []i32,
    t_prev: []i32,
    t_next: []i32,
    t_bkt: []i32,
    b_head: [512]i32,
    b_tail: [512]i32,
    free_stack: []i32,
    free_top: usize,

    fn init(allocator: std.mem.Allocator) !Wheel {
        var w = Wheel{
            .t_exp = try allocator.alloc(i64, MAX_NODES),
            .t_per = try allocator.alloc(i64, MAX_NODES),
            .t_rep = try allocator.alloc(i32, MAX_NODES),
            .t_pay = try allocator.alloc(i64, MAX_NODES),
            .t_st = try allocator.alloc(i32, MAX_NODES),
            .t_prev = try allocator.alloc(i32, MAX_NODES),
            .t_next = try allocator.alloc(i32, MAX_NODES),
            .t_bkt = try allocator.alloc(i32, MAX_NODES),
            .b_head = undefined,
            .b_tail = undefined,
            .free_stack = try allocator.alloc(i32, MAX_NODES),
            .free_top = MAX_NODES,
        };
        @memset(&w.b_head, -1);
        @memset(&w.b_tail, -1);
        @memset(w.t_exp, 0);
        @memset(w.t_per, 0);
        @memset(w.t_rep, 0);
        @memset(w.t_pay, 0);
        @memset(w.t_st, 0);
        @memset(w.t_prev, -1);
        @memset(w.t_next, -1);
        @memset(w.t_bkt, -1);
        for (0..MAX_NODES) |i| {
            w.free_stack[i] = @intCast(MAX_NODES - 1 - i);
        }
        return w;
    }

    fn deinit(w: *Wheel, allocator: std.mem.Allocator) void {
        allocator.free(w.t_exp);
        allocator.free(w.t_per);
        allocator.free(w.t_rep);
        allocator.free(w.t_pay);
        allocator.free(w.t_st);
        allocator.free(w.t_prev);
        allocator.free(w.t_next);
        allocator.free(w.t_bkt);
        allocator.free(w.free_stack);
    }

    fn bktPush(w: *Wheel, b: usize, u: i32) void {
        const uu: usize = @intCast(u);
        const tail = w.b_tail[b];
        w.t_prev[uu] = tail;
        w.t_next[uu] = -1;
        w.t_bkt[uu] = @intCast(b);
        if (tail != -1) {
            w.t_next[@intCast(tail)] = u;
        } else {
            w.b_head[b] = u;
        }
        w.b_tail[b] = u;
    }

    fn bktRemove(w: *Wheel, u: i32) void {
        const uu: usize = @intCast(u);
        const b: usize = @intCast(w.t_bkt[uu]);
        const pr = w.t_prev[uu];
        const nx = w.t_next[uu];
        if (pr != -1) {
            w.t_next[@intCast(pr)] = nx;
        } else {
            w.b_head[b] = nx;
        }
        if (nx != -1) {
            w.t_prev[@intCast(nx)] = pr;
        } else {
            w.b_tail[b] = pr;
        }
        w.t_prev[uu] = -1;
        w.t_next[uu] = -1;
        w.t_bkt[uu] = -1;
    }

    fn scheduleNode(w: *Wheel, u: i32, exp: i64, now: i64) void {
        const uu: usize = @intCast(u);
        w.t_exp[uu] = exp;
        w.t_st[uu] = 1;
        if ((exp - now) < 256) {
            w.bktPush(@intCast(exp & 255), u);
        } else {
            w.bktPush(256 + @as(usize, @intCast((exp >> 8) & 255)), u);
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const ring_h: usize = 16384;
    var w = try Wheel.init(init.gpa);
    defer w.deinit(init.gpa);

    var rng: i64 = 888777666;
    const handles = try init.gpa.alloc(i32, ring_h);
    defer init.gpa.free(handles);
    @memset(handles, -1);

    var h_wr: usize = 0;
    var fired: i64 = 0;
    var canceled: i64 = 0;
    var ck: i64 = 0;

    var now: i64 = 0;
    while (now < 160000) : (now += 1) {
        for (0..3) |_| {
            if (w.free_top > 0) {
                w.free_top -= 1;
                const u = w.free_stack[w.free_top];
                const uu: usize = @intCast(u);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                var delay: i64 = undefined;
                if (@rem(rng, 10) < 6) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    delay = 1 + @rem(rng, 250);
                } else {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    delay = 256 + @rem(rng, 4096);
                }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                var per: i64 = 0;
                var rep: i32 = 0;
                if (@rem(rng, 5) == 0) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    per = 17 + @rem(rng, 200);
                    rep = 2;
                }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const pay = @rem(rng, 100000);
                w.t_per[uu] = per;
                w.t_rep[uu] = rep;
                w.t_pay[uu] = pay;
                w.scheduleNode(u, now + delay, now);
                handles[h_wr] = u;
                h_wr = (h_wr + 1) & 16383;
            }
        }

        rng = (rng * 1103515245 + 12345) & 2147483647;
        const ci: usize = @intCast(rng & 16383);
        const cu = handles[ci];
        if (cu != -1) {
            const cuu: usize = @intCast(cu);
            if (w.t_st[cuu] == 1) {
                w.bktRemove(cu);
                w.t_st[cuu] = 0;
                w.free_stack[w.free_top] = cu;
                w.free_top += 1;
                handles[ci] = -1;
                canceled += 1;
            }
        }

        const tick = now + 1;
        if ((tick & 255) == 0) {
            const cb: usize = 256 + @as(usize, @intCast((tick >> 8) & 255));
            var u = w.b_head[cb];
            w.b_head[cb] = -1;
            w.b_tail[cb] = -1;
            while (u != -1) {
                const uu: usize = @intCast(u);
                const nx = w.t_next[uu];
                w.t_prev[uu] = -1;
                w.t_next[uu] = -1;
                w.t_bkt[uu] = -1;
                w.bktPush(@intCast(w.t_exp[uu] & 255), u);
                u = nx;
            }
        }

        const b0: usize = @intCast(tick & 255);
        var u = w.b_head[b0];
        w.b_head[b0] = -1;
        w.b_tail[b0] = -1;
        while (u != -1) {
            const uu: usize = @intCast(u);
            const nx = w.t_next[uu];
            w.t_prev[uu] = -1;
            w.t_next[uu] = -1;
            w.t_bkt[uu] = -1;
            fired += 1;
            ck = @rem(ck * 31 + w.t_pay[uu] * 7 + tick, MOD_V);
            if (w.t_rep[uu] > 0) {
                w.t_rep[uu] -= 1;
                w.scheduleNode(u, tick + w.t_per[uu], tick);
            } else {
                w.t_st[uu] = 0;
                w.free_stack[w.free_top] = u;
                w.free_top += 1;
            }
            u = nx;
        }
    }

    ck = @rem(ck * 37 + canceled, MOD_V);
    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ fired, ck });
    try writer.interface.flush();
}
