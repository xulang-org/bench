const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1_000_000_007;
    const inf_d: i64 = 1_000_000_000_000;
    const n: usize = 8192;
    const m: usize = 65536;

    const u_arr = try alloc.alloc(usize, m);
    defer alloc.free(u_arr);
    const v_arr = try alloc.alloc(usize, m);
    defer alloc.free(v_arr);
    const w_arr = try alloc.alloc(i64, m);
    defer alloc.free(w_arr);
    const deg = try alloc.alloc(usize, n);
    defer alloc.free(deg);
    @memset(deg, 0);

    var rng: i64 = 55_667_788;
    for (0..m) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const u: usize = @intCast((rng >> 8) & 8191);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var v: usize = @intCast((rng >> 8) & 8191);
        if (v == u) v = (v + 1) & 8191;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        u_arr[i] = u;
        v_arr[i] = v;
        w_arr[i] = 1 + ((rng >> 8) & 255);
        deg[u] += 1;
    }

    const row_ptr = try alloc.alloc(usize, n + 1);
    defer alloc.free(row_ptr);
    const cur_pos = try alloc.alloc(usize, n);
    defer alloc.free(cur_pos);
    row_ptr[0] = 0;
    var acc_p: usize = 0;
    for (0..n) |i| {
        cur_pos[i] = acc_p;
        acc_p += deg[i];
        row_ptr[i + 1] = acc_p;
    }
    const col_idx = try alloc.alloc(usize, m);
    defer alloc.free(col_idx);
    const col_w = try alloc.alloc(i64, m);
    defer alloc.free(col_w);
    for (0..m) |i| {
        const u = u_arr[i];
        const p = cur_pos[u];
        cur_pos[u] += 1;
        col_idx[p] = v_arr[i];
        col_w[p] = w_arr[i];
    }

    const dist = try alloc.alloc(i64, n);
    defer alloc.free(dist);
    const heap_d = try alloc.alloc(i64, m + n);
    defer alloc.free(heap_d);
    const heap_v = try alloc.alloc(usize, m + n);
    defer alloc.free(heap_v);

    var total_settled: i64 = 0;
    var ck: i64 = 0;
    for (0..16) |s_idx| {
        const src: usize = (s_idx * 509 + 17) & 8191;
        for (0..n) |i| dist[i] = inf_d;
        dist[src] = 0;
        var hsize: usize = 1;
        heap_d[0] = 0;
        heap_v[0] = src;

        while (hsize > 0) {
            const d = heap_d[0];
            const u = heap_v[0];
            hsize -= 1;
            if (hsize > 0) {
                heap_d[0] = heap_d[hsize];
                heap_v[0] = heap_v[hsize];
                var p: usize = 0;
                while (true) {
                    const lch = p * 2 + 1;
                    if (lch >= hsize) break;
                    var sm = lch;
                    const rch = lch + 1;
                    if (rch < hsize and (heap_d[rch] < heap_d[lch] or (heap_d[rch] == heap_d[lch] and heap_v[rch] < heap_v[lch]))) sm = rch;
                    if (heap_d[p] < heap_d[sm] or (heap_d[p] == heap_d[sm] and heap_v[p] <= heap_v[sm])) break;
                    const td = heap_d[p];
                    heap_d[p] = heap_d[sm];
                    heap_d[sm] = td;
                    const tv = heap_v[p];
                    heap_v[p] = heap_v[sm];
                    heap_v[sm] = tv;
                    p = sm;
                }
            }
            if (d == dist[u]) {
                total_settled += 1;
                for (row_ptr[u]..row_ptr[u + 1]) |e| {
                    const v = col_idx[e];
                    const nd = d + col_w[e];
                    if (nd < dist[v]) {
                        dist[v] = nd;
                        var cp = hsize;
                        hsize += 1;
                        heap_d[cp] = nd;
                        heap_v[cp] = v;
                        while (cp > 0) {
                            const par = (cp - 1) / 2;
                            if (heap_d[par] < heap_d[cp] or (heap_d[par] == heap_d[cp] and heap_v[par] <= heap_v[cp])) break;
                            const td = heap_d[par];
                            heap_d[par] = heap_d[cp];
                            heap_d[cp] = td;
                            const tv = heap_v[par];
                            heap_v[par] = heap_v[cp];
                            heap_v[cp] = tv;
                            cp = par;
                        }
                    }
                }
            }
        }
        var h: i64 = 0;
        for (0..n) |i| {
            if (dist[i] < inf_d) h = @rem(h * 131 + dist[i], mod_v);
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_settled, ck });
    try writer.interface.flush();
}
