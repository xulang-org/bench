const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1_000_000_007;
    const n_posts: usize = 4000;
    const n_tags: usize = 96;

    var zipf_cdf: [n_tags]i64 = undefined;
    var w_sum: i64 = 0;
    for (0..n_tags) |t| {
        w_sum += @divTrunc(100000, @as(i64, @intCast(t)) + 4);
        zipf_cdf[t] = w_sum;
    }

    const post_tag_off = try alloc.alloc(usize, n_posts);
    defer alloc.free(post_tag_off);
    const post_tag_cnt = try alloc.alloc(usize, n_posts);
    defer alloc.free(post_tag_cnt);
    const post_tags = try alloc.alloc(usize, n_posts * 6);
    defer alloc.free(post_tags);
    var tag_deg: [n_tags]usize = @splat(0);

    var pt_len: usize = 0;
    var rng: i64 = 44_882_211;
    for (0..n_posts) |p| {
        post_tag_off[p] = pt_len;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const nt: usize = 3 + @as(usize, @intCast(@rem(rng, 4)));
        var added: usize = 0;
        while (added < nt) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const rval = @rem(rng, w_sum);
            var lo: usize = 0;
            var hi: usize = n_tags - 1;
            while (lo < hi) {
                const mid = (lo + hi) / 2;
                if (zipf_cdf[mid] <= rval) lo = mid + 1 else hi = mid;
            }
            var dup = false;
            for (0..added) |k| {
                if (post_tags[post_tag_off[p] + k] == lo) {
                    dup = true;
                    break;
                }
            }
            if (!dup) {
                post_tags[pt_len] = lo;
                pt_len += 1;
                tag_deg[lo] += 1;
                added += 1;
            }
        }
        post_tag_cnt[p] = added;
    }

    var tag_head: [n_tags + 1]usize = undefined;
    var tag_cur: [n_tags]usize = undefined;
    var acc: usize = 0;
    for (0..n_tags) |t| {
        tag_head[t] = acc;
        tag_cur[t] = acc;
        acc += tag_deg[t];
    }
    tag_head[n_tags] = acc;
    const tag_posts = try alloc.alloc(usize, acc);
    defer alloc.free(tag_posts);
    for (0..n_posts) |p| {
        const off_p = post_tag_off[p];
        const cnt_p = post_tag_cnt[p];
        for (0..cnt_p) |k| {
            const tg = post_tags[off_p + k];
            tag_posts[tag_cur[tg]] = p;
            tag_cur[tg] += 1;
        }
    }

    const counts = try alloc.alloc(i64, n_posts);
    defer alloc.free(counts);
    @memset(counts, 0);
    const seen = try alloc.alloc(i32, n_posts);
    defer alloc.free(seen);
    @memset(seen, -1);
    const touched = try alloc.alloc(usize, n_posts);
    defer alloc.free(touched);

    var total_pairs: i64 = 0;
    var ck: i64 = 0;
    const mults = [5]i64{ 1, 3, 5, 7, 11 };

    for (0..n_posts) |p| {
        const p_i: i32 = @intCast(p);
        const off_p = post_tag_off[p];
        const cnt_p = post_tag_cnt[p];
        var n_touched: usize = 0;
        for (0..cnt_p) |k| {
            const tg = post_tags[off_p + k];
            for (tag_head[tg]..tag_head[tg + 1]) |j| {
                const q = tag_posts[j];
                if (q != p) {
                    if (seen[q] != p_i) {
                        seen[q] = p_i;
                        counts[q] = 1;
                        touched[n_touched] = q;
                        n_touched += 1;
                    } else {
                        counts[q] += 1;
                    }
                }
            }
        }
        var top_id: [5]i32 = .{ -1, -1, -1, -1, -1 };
        var top_s: [5]i64 = .{ 0, 0, 0, 0, 0 };
        for (0..n_touched) |ti| {
            const q = touched[ti];
            const q_i: i32 = @intCast(q);
            const key = counts[q] * 100000 + (50000 - @as(i64, q_i));
            if (key > top_s[0]) {
                top_s[4] = top_s[3];
                top_id[4] = top_id[3];
                top_s[3] = top_s[2];
                top_id[3] = top_id[2];
                top_s[2] = top_s[1];
                top_id[2] = top_id[1];
                top_s[1] = top_s[0];
                top_id[1] = top_id[0];
                top_s[0] = key;
                top_id[0] = q_i;
            } else if (key > top_s[1]) {
                top_s[4] = top_s[3];
                top_id[4] = top_id[3];
                top_s[3] = top_s[2];
                top_id[3] = top_id[2];
                top_s[2] = top_s[1];
                top_id[2] = top_id[1];
                top_s[1] = key;
                top_id[1] = q_i;
            } else if (key > top_s[2]) {
                top_s[4] = top_s[3];
                top_id[4] = top_id[3];
                top_s[3] = top_s[2];
                top_id[3] = top_id[2];
                top_s[2] = key;
                top_id[2] = q_i;
            } else if (key > top_s[3]) {
                top_s[4] = top_s[3];
                top_id[4] = top_id[3];
                top_s[3] = key;
                top_id[3] = q_i;
            } else if (key > top_s[4]) {
                top_s[4] = key;
                top_id[4] = q_i;
            }
        }
        var h: i64 = 0;
        for (0..5) |i| {
            if (top_id[i] != -1) {
                total_pairs += 1;
                const tid: usize = @intCast(top_id[i]);
                h += (@as(i64, top_id[i]) + 1) * counts[tid] * mults[i];
            }
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_pairs, ck });
    try writer.interface.flush();
}
