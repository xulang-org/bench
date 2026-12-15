const std = @import("std");

fn sortSlice(arr: []i32, lo: usize, hi: usize) void {
    if (lo + 1 >= hi) return;
    const lo_i: isize = @intCast(lo);
    var i: usize = lo + 1;
    while (i < hi) : (i += 1) {
        const key = arr[i];
        var j: isize = @as(isize, @intCast(i)) - 1;
        while (j >= lo_i and arr[@intCast(j)] > key) {
            arr[@intCast(j + 1)] = arr[@intCast(j)];
            j -= 1;
        }
        arr[@intCast(j + 1)] = key;
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const n: usize = 4096;
    const raw_m: usize = 65536;

    const raw_u = try alloc.alloc(i32, raw_m);
    defer alloc.free(raw_u);
    const raw_v = try alloc.alloc(i32, raw_m);
    defer alloc.free(raw_v);
    const raw_deg = try alloc.alloc(i32, n);
    defer alloc.free(raw_deg);
    @memset(raw_deg, 0);

    var rng: i64 = 77112233;
    for (0..raw_m) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var u: i32 = 0;
        var v: i32 = 0;
        if ((rng & 3) != 0) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const base: i32 = @intCast(((rng >> 12) & 7) * 512);
            u = base + @as(i32, @intCast(rng & 255));
            rng = (rng * 1103515245 + 12345) & 2147483647;
            v = base + @as(i32, @intCast(rng & 255));
        } else {
            u = @intCast((rng >> 8) & 4095);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            v = @intCast((rng >> 8) & 4095);
        }
        if (u == v) v = (v + 1) & 4095;
        if (u > v) {
            const t = u;
            u = v;
            v = t;
        }
        raw_u[i] = u;
        raw_v[i] = v;
        raw_deg[@intCast(u)] += 1;
        raw_deg[@intCast(v)] += 1;
    }

    const u_ptr = try alloc.alloc(usize, n + 1);
    defer alloc.free(u_ptr);
    const u_cur = try alloc.alloc(usize, n);
    defer alloc.free(u_cur);
    u_ptr[0] = 0;
    var acc: usize = 0;
    for (0..n) |i| {
        u_cur[i] = acc;
        acc += @intCast(raw_deg[i]);
        u_ptr[i + 1] = acc;
    }

    const u_adj = try alloc.alloc(i32, acc);
    defer alloc.free(u_adj);
    for (0..raw_m) |i| {
        const u: usize = @intCast(raw_u[i]);
        const v: usize = @intCast(raw_v[i]);
        u_adj[u_cur[u]] = raw_v[i];
        u_cur[u] += 1;
        u_adj[u_cur[v]] = raw_u[i];
        u_cur[v] += 1;
    }

    const true_deg = try alloc.alloc(i32, n);
    defer alloc.free(true_deg);
    const dedup_end = try alloc.alloc(usize, n);
    defer alloc.free(dedup_end);
    for (0..n) |i| {
        const beg = u_ptr[i];
        const end_p = u_ptr[i + 1];
        sortSlice(u_adj, beg, end_p);
        var w = beg;
        var prev: i32 = -1;
        for (beg..end_p) |r| {
            const val = u_adj[r];
            if (val != prev) {
                u_adj[w] = val;
                w += 1;
                prev = val;
            }
        }
        dedup_end[i] = w;
        true_deg[i] = @intCast(w - beg);
    }

    const dir_deg = try alloc.alloc(usize, n);
    defer alloc.free(dir_deg);
    @memset(dir_deg, 0);
    for (0..n) |u| {
        const du = true_deg[u];
        for (u_ptr[u]..dedup_end[u]) |r| {
            const v: usize = @intCast(u_adj[r]);
            const dv = true_deg[v];
            if (du < dv or (du == dv and u < v)) dir_deg[u] += 1;
        }
    }

    const row_ptr = try alloc.alloc(usize, n + 1);
    defer alloc.free(row_ptr);
    row_ptr[0] = 0;
    var dir_m: usize = 0;
    for (0..n) |i| {
        dir_m += dir_deg[i];
        row_ptr[i + 1] = dir_m;
    }
    const col_idx = try alloc.alloc(i32, dir_m);
    defer alloc.free(col_idx);
    for (0..n) |u| {
        const du = true_deg[u];
        var w = row_ptr[u];
        for (u_ptr[u]..dedup_end[u]) |r| {
            const v_i = u_adj[r];
            const v: usize = @intCast(v_i);
            const dv = true_deg[v];
            if (du < dv or (du == dv and u < v)) {
                col_idx[w] = v_i;
                w += 1;
            }
        }
        sortSlice(col_idx, row_ptr[u], w);
    }

    var total_tris: i64 = 0;
    var ck: i64 = 0;
    for (0..24) |pass_u| {
        const pass: i64 = @intCast(pass_u);
        var tris: i64 = 0;
        var h: i64 = 0;
        for (0..n) |u| {
            const u_i: i64 = @intCast(u);
            const u_beg = row_ptr[u];
            const u_end = row_ptr[u + 1];
            for (u_beg..u_end) |ei| {
                const v: usize = @intCast(col_idx[ei]);
                var p1 = u_beg;
                var p2 = row_ptr[v];
                const v_end = row_ptr[v + 1];
                while (p1 < u_end and p2 < v_end) {
                    const a = col_idx[p1];
                    const b = col_idx[p2];
                    if (a == b) {
                        tris += 1;
                        h = @rem(h * 33 + @as(i64, a) + u_i + pass, mod_v);
                        p1 += 1;
                        p2 += 1;
                    } else if (a < b) {
                        p1 += 1;
                    } else {
                        p2 += 1;
                    }
                }
            }
        }
        total_tris += tris;
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_tris, ck });
    try writer.interface.flush();
}
