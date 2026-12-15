const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n: usize = 8192;
    const m: usize = 98304;
    const iters: usize = 150;
    const damp: f64 = 0.85;

    const u_arr = try alloc.alloc(usize, m);
    defer alloc.free(u_arr);
    const v_arr = try alloc.alloc(usize, m);
    defer alloc.free(v_arr);
    const out_deg = try alloc.alloc(usize, n);
    defer alloc.free(out_deg);
    const in_deg = try alloc.alloc(usize, n);
    defer alloc.free(in_deg);
    @memset(out_deg, 0);
    @memset(in_deg, 0);

    var rng: i64 = 123456789;
    for (0..m) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var u: usize = 0;
        if ((rng & 3) == 0) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            u = @intCast(rng & 255);
        } else {
            u = @intCast((rng >> 8) & 8191);
        }
        rng = (rng * 1103515245 + 12345) & 2147483647;
        var v: usize = @intCast((rng >> 8) & 8191);
        if (v == u) v = (v + 1) & 8191;
        u_arr[i] = u;
        v_arr[i] = v;
        out_deg[u] += 1;
        in_deg[v] += 1;
    }

    const row_ptr = try alloc.alloc(usize, n + 1);
    defer alloc.free(row_ptr);
    const cur_pos = try alloc.alloc(usize, n);
    defer alloc.free(cur_pos);
    row_ptr[0] = 0;
    var acc_p: usize = 0;
    for (0..n) |i| {
        cur_pos[i] = acc_p;
        acc_p += in_deg[i];
        row_ptr[i + 1] = acc_p;
    }
    const col_idx = try alloc.alloc(usize, m);
    defer alloc.free(col_idx);
    for (0..m) |i| {
        const v = v_arr[i];
        col_idx[cur_pos[v]] = u_arr[i];
        cur_pos[v] += 1;
    }

    const dangling = try alloc.alloc(usize, n);
    defer alloc.free(dangling);
    var d_cnt: usize = 0;
    for (0..n) |i| {
        if (out_deg[i] == 0) {
            dangling[d_cnt] = i;
            d_cnt += 1;
        }
    }

    const inv_n: f64 = 1.0 / @as(f64, @floatFromInt(n));
    const base_score: f64 = (1.0 - damp) * inv_n;
    const scores = try alloc.alloc(f64, n);
    defer alloc.free(scores);
    const next_scores = try alloc.alloc(f64, n);
    defer alloc.free(next_scores);
    const contrib = try alloc.alloc(f64, n);
    defer alloc.free(contrib);
    @memset(scores, inv_n);

    var last_l1: f64 = 0.0;
    for (0..iters) |_| {
        var dsum: f64 = 0.0;
        for (0..d_cnt) |i| {
            dsum += scores[dangling[i]];
        }
        const d_term = base_score + damp * dsum * inv_n;
        for (0..n) |i| {
            const od = out_deg[i];
            contrib[i] = if (od > 0) (scores[i] / @as(f64, @floatFromInt(od))) else 0.0;
        }
        var l1: f64 = 0.0;
        for (0..n) |v| {
            var sum: f64 = 0.0;
            const beg = row_ptr[v];
            const end_p = row_ptr[v + 1];
            for (beg..end_p) |e| {
                sum += contrib[col_idx[e]];
            }
            const ns = d_term + damp * sum;
            next_scores[v] = ns;
            l1 += @abs(ns - scores[v]);
        }
        @memcpy(scores, next_scores);
        last_l1 = l1;
    }

    var top_id: usize = 0;
    var top_val: f64 = scores[0];
    var top_sum: f64 = 0.0;
    for (0..n) |i| {
        if (scores[i] > top_val) {
            top_val = scores[i];
            top_id = i;
        }
        if ((i & 31) == 0) top_sum += scores[i];
    }
    const scaled = last_l1 * 10000000.0 + top_sum * 10000000.0 + top_val * 10000000.0;
    const rounded: i64 = @intFromFloat(@floor(scaled + 0.5));

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ top_id, rounded });
    try writer.interface.flush();
}
