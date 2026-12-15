const std = @import("std");

const Heap = struct {
    ev_t: []i64,
    ev_id: []i64,
    ev_node: []i32,
    ev_dst: []i32,
    ev_hops: []i32,
    hsz: usize,

    inline fn less(h: *const Heap, i: usize, j: usize) bool {
        if (h.ev_t[i] != h.ev_t[j]) return h.ev_t[i] < h.ev_t[j];
        return h.ev_id[i] < h.ev_id[j];
    }

    inline fn push(h: *Heap, t: i64, id: i64, nd: i32, dst: i32, hops: i32) void {
        var idx = h.hsz;
        h.hsz += 1;
        h.ev_t[idx] = t;
        h.ev_id[idx] = id;
        h.ev_node[idx] = nd;
        h.ev_dst[idx] = dst;
        h.ev_hops[idx] = hops;
        while (idx > 0) {
            const par = (idx - 1) / 2;
            if (!h.less(idx, par)) break;
            const tt = h.ev_t[par];
            const ti = h.ev_id[par];
            const tn = h.ev_node[par];
            const td = h.ev_dst[par];
            const tl = h.ev_hops[par];
            h.ev_t[par] = h.ev_t[idx];
            h.ev_id[par] = h.ev_id[idx];
            h.ev_node[par] = h.ev_node[idx];
            h.ev_dst[par] = h.ev_dst[idx];
            h.ev_hops[par] = h.ev_hops[idx];
            h.ev_t[idx] = tt;
            h.ev_id[idx] = ti;
            h.ev_node[idx] = tn;
            h.ev_dst[idx] = td;
            h.ev_hops[idx] = tl;
            idx = par;
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const n_pkts: i64 = 65000;
    const max_ev: usize = 65536;
    var link_free: [128]i64 = undefined;
    @memset(&link_free, 0);

    var heap = Heap{
        .ev_t = try init.gpa.alloc(i64, max_ev),
        .ev_id = try init.gpa.alloc(i64, max_ev),
        .ev_node = try init.gpa.alloc(i32, max_ev),
        .ev_dst = try init.gpa.alloc(i32, max_ev),
        .ev_hops = try init.gpa.alloc(i32, max_ev),
        .hsz = 0,
    };
    defer init.gpa.free(heap.ev_t);
    defer init.gpa.free(heap.ev_id);
    defer init.gpa.free(heap.ev_node);
    defer init.gpa.free(heap.ev_dst);
    defer init.gpa.free(heap.ev_hops);

    var rng: i64 = 123987456;
    for (0..32) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const ii: i32 = @intCast(i);
        const dst: i32 = (ii + 5 + @as(i32, @intCast(@rem(rng, 27)))) & 31;
        heap.push(@as(i64, ii * 7) + (rng & 15), @intCast(i), ii, dst, 0);
    }

    var next_pid: i64 = 32;
    var delivered: i64 = 0;
    var total_hops: i64 = 0;
    var ck: i64 = 0;
    while (heap.hsz > 0) {
        const now = heap.ev_t[0];
        const id = heap.ev_id[0];
        const cur = heap.ev_node[0];
        const dst = heap.ev_dst[0];
        const hops = heap.ev_hops[0];
        heap.hsz -= 1;
        if (heap.hsz > 0) {
            heap.ev_t[0] = heap.ev_t[heap.hsz];
            heap.ev_id[0] = heap.ev_id[heap.hsz];
            heap.ev_node[0] = heap.ev_node[heap.hsz];
            heap.ev_dst[0] = heap.ev_dst[heap.hsz];
            heap.ev_hops[0] = heap.ev_hops[heap.hsz];
            var p: usize = 0;
            while (true) {
                const lch = p * 2 + 1;
                if (lch >= heap.hsz) break;
                var sm = lch;
                const rch = lch + 1;
                if (rch < heap.hsz and heap.less(rch, lch)) sm = rch;
                if (!heap.less(sm, p)) break;
                const tt = heap.ev_t[p];
                const ti = heap.ev_id[p];
                const tn = heap.ev_node[p];
                const td = heap.ev_dst[p];
                const tl = heap.ev_hops[p];
                heap.ev_t[p] = heap.ev_t[sm];
                heap.ev_id[p] = heap.ev_id[sm];
                heap.ev_node[p] = heap.ev_node[sm];
                heap.ev_dst[p] = heap.ev_dst[sm];
                heap.ev_hops[p] = heap.ev_hops[sm];
                heap.ev_t[sm] = tt;
                heap.ev_id[sm] = ti;
                heap.ev_node[sm] = tn;
                heap.ev_dst[sm] = td;
                heap.ev_hops[sm] = tl;
                p = sm;
            }
        }

        if (hops == 0 and next_pid < n_pkts) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const ndst: i32 = (cur + 3 + @as(i32, @intCast(@rem(rng, 29)))) & 31;
            const dt = 8 + ((rng >> 8) & 15);
            heap.push(now + dt, next_pid, cur, ndst, 0);
            next_pid += 1;
        }

        if (cur == dst) {
            delivered += 1;
            total_hops += @as(i64, hops);
            ck = @rem(ck * 31 + id + @as(i64, hops) * 17 + (now & 4095), mod_v);
        } else {
            const cr = cur >> 3;
            const cc = cur & 7;
            const dr = dst >> 3;
            const dc = dst & 7;
            var dir: i32 = undefined;
            var nxt: i32 = undefined;
            if (cc < dc) {
                dir = 3;
                nxt = cur + 1;
            } else if (cc > dc) {
                dir = 2;
                nxt = cur - 1;
            } else if (cr < dr) {
                dir = 1;
                nxt = cur + 8;
            } else {
                dir = 0;
                nxt = cur - 8;
            }
            const lidx: usize = @intCast(cur * 4 + dir);
            const tx_start = @max(link_free[lidx], now);
            const tx_done = tx_start + 3 + (id & 3);
            link_free[lidx] = tx_done;
            heap.push(tx_done + 5, id, nxt, dst, hops + 1);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ delivered, @rem(ck * 13 + total_hops, mod_v) });
    try writer.interface.flush();
}
