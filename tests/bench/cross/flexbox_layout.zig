const std = @import("std");

const FlexTree = struct {
    dir: []i64,
    wrap: []i64,
    grow: []i64,
    shrink: []i64,
    basis: []i64,
    min_w: []i64,
    max_w: []i64,
    min_h: []i64,
    max_h: []i64,
    pad: []i64,
    gap: []i64,
    pref_w: []i64,
    pref_h: []i64,
    first_ch: []i32,
    next_sib: []i32,
    meas_w: []i64,
    meas_h: []i64,
    out_x: []i64,
    out_y: []i64,
    out_w: []i64,
    out_h: []i64,
};

inline fn clampV(v: i64, lo: i64, hi: i64) i64 {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}

fn measurePass(ft: *FlexTree, post_order: []const i32) void {
    for (post_order) |u_i| {
        const u: usize = @intCast(u_i);
        const fc = ft.first_ch[u];
        if (fc == -1) {
            ft.meas_w[u] = clampV(ft.pref_w[u], ft.min_w[u], ft.max_w[u]);
            ft.meas_h[u] = clampV(ft.pref_h[u], ft.min_h[u], ft.max_h[u]);
        } else {
            const is_row = (ft.dir[u] == 0);
            const g = ft.gap[u];
            const p2 = ft.pad[u] * 2;
            var main_sum: i64 = 0;
            var cross_max: i64 = 0;
            var cnt: i64 = 0;
            var ch = fc;
            while (ch != -1) {
                const ch_u: usize = @intCast(ch);
                const cw = ft.meas_w[ch_u];
                const ch_h = ft.meas_h[ch_u];
                if (is_row) {
                    main_sum += cw;
                    if (ch_h > cross_max) cross_max = ch_h;
                } else {
                    main_sum += ch_h;
                    if (cw > cross_max) cross_max = cw;
                }
                cnt += 1;
                ch = ft.next_sib[ch_u];
            }
            if (cnt > 1) main_sum += g * (cnt - 1);
            var rw = if (is_row) (main_sum + p2) else (cross_max + p2);
            var rh = if (is_row) (cross_max + p2) else (main_sum + p2);
            if (ft.pref_w[u] > 0) rw = ft.pref_w[u];
            if (ft.pref_h[u] > 0) rh = ft.pref_h[u];
            ft.meas_w[u] = clampV(rw, ft.min_w[u], ft.max_w[u]);
            ft.meas_h[u] = clampV(rh, ft.min_h[u], ft.max_h[u]);
        }
    }
}

fn layoutPass(ft: *FlexTree, pre_order: []const i32, ch_buf: []i32, base_buf: []i64) void {
    for (pre_order) |u_i| {
        const u: usize = @intCast(u_i);
        const fc = ft.first_ch[u];
        if (fc == -1) continue;
        const is_row = (ft.dir[u] == 0);
        const do_wrap = (ft.wrap[u] == 1);
        const pad = ft.pad[u];
        const g = ft.gap[u];
        var inner_w = ft.out_w[u] - pad * 2;
        var inner_h = ft.out_h[u] - pad * 2;
        if (inner_w < 0) inner_w = 0;
        if (inner_h < 0) inner_h = 0;
        const avail_main = if (is_row) inner_w else inner_h;
        const avail_cross = if (is_row) inner_h else inner_w;

        var cnt: usize = 0;
        var ch = fc;
        while (ch != -1) {
            const ch_u: usize = @intCast(ch);
            ch_buf[cnt] = ch;
            var b = ft.basis[ch_u];
            if (b < 0) b = if (is_row) ft.meas_w[ch_u] else ft.meas_h[ch_u];
            base_buf[cnt] = b;
            cnt += 1;
            ch = ft.next_sib[ch_u];
        }

        var line_start: usize = 0;
        var cross_cursor = pad;
        while (line_start < cnt) {
            var line_end = line_start + 1;
            var used_main = base_buf[line_start];
            if (do_wrap) {
                while (line_end < cnt) {
                    const cand = used_main + g + base_buf[line_end];
                    if (cand > avail_main) break;
                    used_main = cand;
                    line_end += 1;
                }
            } else {
                while (line_end < cnt) {
                    used_main += g + base_buf[line_end];
                    line_end += 1;
                }
            }
            const free_space = avail_main - used_main;
            var sum_grow: i64 = 0;
            var sum_shrink_w: i64 = 0;
            for (line_start..line_end) |k| {
                const cid: usize = @intCast(ch_buf[k]);
                sum_grow += ft.grow[cid];
                sum_shrink_w += ft.shrink[cid] * base_buf[k];
            }
            var main_cursor = pad;
            var line_cross: i64 = 0;
            for (line_start..line_end) |k| {
                const cid: usize = @intCast(ch_buf[k]);
                var sz = base_buf[k];
                if (free_space > 0 and sum_grow > 0 and ft.grow[cid] > 0) {
                    sz += @divTrunc(free_space * ft.grow[cid], sum_grow);
                } else if (free_space < 0 and sum_shrink_w > 0 and ft.shrink[cid] > 0) {
                    sz += @divTrunc(free_space * ft.shrink[cid] * base_buf[k], sum_shrink_w);
                    if (sz < 0) sz = 0;
                }
                var cw: i64 = 0;
                var ch_h: i64 = 0;
                if (is_row) {
                    cw = clampV(sz, ft.min_w[cid], ft.max_w[cid]);
                    const raw_h = if (!do_wrap and ft.pref_h[cid] == 0) avail_cross else ft.meas_h[cid];
                    ch_h = clampV(raw_h, ft.min_h[cid], ft.max_h[cid]);
                    ft.out_x[cid] = ft.out_x[u] + main_cursor;
                    ft.out_y[cid] = ft.out_y[u] + cross_cursor;
                    main_cursor += cw + g;
                    if (ch_h > line_cross) line_cross = ch_h;
                } else {
                    ch_h = clampV(sz, ft.min_h[cid], ft.max_h[cid]);
                    const raw_w = if (!do_wrap and ft.pref_w[cid] == 0) avail_cross else ft.meas_w[cid];
                    cw = clampV(raw_w, ft.min_w[cid], ft.max_w[cid]);
                    ft.out_x[cid] = ft.out_x[u] + cross_cursor;
                    ft.out_y[cid] = ft.out_y[u] + main_cursor;
                    main_cursor += ch_h + g;
                    if (cw > line_cross) line_cross = cw;
                }
                ft.out_w[cid] = cw;
                ft.out_h[cid] = ch_h;
            }
            cross_cursor += line_cross + g;
            line_start = line_end;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const n: usize = 1024;
    const frames: usize = 480;

    var ft = FlexTree{
        .dir = try alloc.alloc(i64, n),
        .wrap = try alloc.alloc(i64, n),
        .grow = try alloc.alloc(i64, n),
        .shrink = try alloc.alloc(i64, n),
        .basis = try alloc.alloc(i64, n),
        .min_w = try alloc.alloc(i64, n),
        .max_w = try alloc.alloc(i64, n),
        .min_h = try alloc.alloc(i64, n),
        .max_h = try alloc.alloc(i64, n),
        .pad = try alloc.alloc(i64, n),
        .gap = try alloc.alloc(i64, n),
        .pref_w = try alloc.alloc(i64, n),
        .pref_h = try alloc.alloc(i64, n),
        .first_ch = try alloc.alloc(i32, n),
        .next_sib = try alloc.alloc(i32, n),
        .meas_w = try alloc.alloc(i64, n),
        .meas_h = try alloc.alloc(i64, n),
        .out_x = try alloc.alloc(i64, n),
        .out_y = try alloc.alloc(i64, n),
        .out_w = try alloc.alloc(i64, n),
        .out_h = try alloc.alloc(i64, n),
    };
    defer {
        alloc.free(ft.dir);
        alloc.free(ft.wrap);
        alloc.free(ft.grow);
        alloc.free(ft.shrink);
        alloc.free(ft.basis);
        alloc.free(ft.min_w);
        alloc.free(ft.max_w);
        alloc.free(ft.min_h);
        alloc.free(ft.max_h);
        alloc.free(ft.pad);
        alloc.free(ft.gap);
        alloc.free(ft.pref_w);
        alloc.free(ft.pref_h);
        alloc.free(ft.first_ch);
        alloc.free(ft.next_sib);
        alloc.free(ft.meas_w);
        alloc.free(ft.meas_h);
        alloc.free(ft.out_x);
        alloc.free(ft.out_y);
        alloc.free(ft.out_w);
        alloc.free(ft.out_h);
    }

    @memset(ft.dir, 0);
    @memset(ft.wrap, 0);
    @memset(ft.grow, 0);
    @memset(ft.min_w, 0);
    @memset(ft.min_h, 0);
    @memset(ft.pad, 0);
    @memset(ft.gap, 0);
    @memset(ft.pref_w, 0);
    @memset(ft.pref_h, 0);
    @memset(ft.meas_w, 0);
    @memset(ft.meas_h, 0);
    @memset(ft.out_x, 0);
    @memset(ft.out_y, 0);
    @memset(ft.out_w, 0);
    @memset(ft.out_h, 0);

    const last_ch = try alloc.alloc(i32, n);
    defer alloc.free(last_ch);

    for (0..n) |i| {
        ft.shrink[i] = 256;
        ft.basis[i] = -1;
        ft.max_w[i] = 1000000;
        ft.max_h[i] = 1000000;
        ft.first_ch[i] = -1;
        ft.next_sib[i] = -1;
        last_ch[i] = -1;
    }

    for (1..n) |i| {
        const p: usize = (i - 1) / 5;
        if (ft.first_ch[p] == -1) {
            ft.first_ch[p] = @intCast(i);
        } else {
            ft.next_sib[@intCast(last_ch[p])] = @intCast(i);
        }
        last_ch[p] = @intCast(i);
    }

    var rng: i64 = 55119933;
    for (0..n) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ft.dir[i] = rng & 1;
        if ((i % 7) == 0) ft.wrap[i] = 1;
        ft.grow[i] = ((rng >> 2) & 3) * 128;
        ft.shrink[i] = 128 + ((rng >> 4) & 3) * 64;
        if ((rng & 7) == 0) ft.basis[i] = (20 + @rem(rng >> 8, 80)) * 256;
        const i64_idx: i64 = @intCast(i);
        ft.pad[i] = (2 + (i64_idx & 3) * 2) * 256;
        ft.gap[i] = (2 + ((i64_idx >> 2) & 3)) * 256;
        ft.min_w[i] = 8 * 256;
        ft.min_h[i] = 8 * 256;
        ft.max_w[i] = 2000 * 256;
        ft.max_h[i] = 2000 * 256;
        if (ft.first_ch[i] == -1) {
            ft.pref_w[i] = (24 + @rem(rng >> 6, 96)) * 256;
            ft.pref_h[i] = (16 + @rem(rng >> 10, 48)) * 256;
        }
    }

    const pre = try alloc.alloc(i32, n);
    defer alloc.free(pre);
    const post = try alloc.alloc(i32, n);
    defer alloc.free(post);

    var qh: usize = 0;
    var qt: usize = 1;
    pre[0] = 0;
    while (qh < qt) {
        const u: usize = @intCast(pre[qh]);
        qh += 1;
        var ch = ft.first_ch[u];
        while (ch != -1) {
            pre[qt] = ch;
            qt += 1;
            ch = ft.next_sib[@intCast(ch)];
        }
    }
    for (0..n) |i| {
        post[i] = pre[n - 1 - i];
    }

    var ch_buf: [32]i32 = undefined;
    var base_buf: [32]i64 = undefined;
    var total_laid_out: i64 = 0;
    var ck: i64 = 0;
    for (0..frames) |fr| {
        const fr_i: i64 = @intCast(fr);
        ft.out_x[0] = 0;
        ft.out_y[0] = 0;
        ft.out_w[0] = (800 + @rem(fr_i, 60) * 12) * 256;
        ft.out_h[0] = (600 + @rem(fr_i, 40) * 8) * 256;
        for (0..32) |k| {
            const k_i: i64 = @intCast(k);
            const lid: usize = @intCast(256 + @rem(fr_i * 29 + k_i * 23, @as(i64, @intCast(n - 256))));
            if (ft.first_ch[lid] == -1) {
                ft.pref_w[lid] = (20 + @rem(fr_i + k_i * 7, 100)) * 256;
            }
        }
        measurePass(&ft, post);
        layoutPass(&ft, pre, &ch_buf, &base_buf);
        total_laid_out += @intCast(n);
        var h: i64 = 0;
        for (0..n) |i| {
            h = @rem(h * 33 + (ft.out_x[i] >> 8) + (ft.out_y[i] >> 8) * 3 + (ft.out_w[i] >> 8) * 7 + (ft.out_h[i] >> 8) * 11, mod_v);
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_laid_out, ck });
    try writer.interface.flush();
}
