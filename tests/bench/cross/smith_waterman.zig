const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const n_pairs: usize = 120;
    const seq_len: usize = 256;
    const match_s: i64 = 3;
    const mismatch_s: i64 = -2;
    const gap_open: i64 = -5;
    const gap_ext: i64 = -1;

    var seq_a: [seq_len]i64 = undefined;
    var seq_b: [seq_len]i64 = undefined;
    var h_prev: [seq_len + 1]i64 = undefined;
    var h_curr: [seq_len + 1]i64 = undefined;
    var e_row: [seq_len + 1]i64 = undefined;

    var rng: i64 = 192837465;
    var total_best: i64 = 0;
    var ck: i64 = 0;

    for (0..n_pairs) |_| {
        for (0..seq_len) |i| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const b = (rng >> 8) & 3;
            seq_a[i] = b;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            if (@rem(rng, 5) == 0) {
                seq_b[i] = (b + 1 + @rem(rng >> 4, 3)) & 3;
            } else {
                seq_b[i] = b;
            }
        }
        @memset(&h_prev, 0);
        @memset(&e_row, -1000000);

        var best_score: i64 = 0;
        var best_end_i: i64 = 0;
        var best_end_j: i64 = 0;
        for (1..seq_len + 1) |r| {
            const ai = seq_a[r - 1];
            h_curr[0] = 0;
            var f: i64 = -1000000;
            for (1..seq_len + 1) |c| {
                const sub = if (ai == seq_b[c - 1]) match_s else mismatch_s;
                const e1 = h_prev[c] + gap_open;
                const e2 = e_row[c] + gap_ext;
                const ev = @max(e2, e1);
                e_row[c] = ev;

                const f1 = h_curr[c - 1] + gap_open;
                const f2 = f + gap_ext;
                f = @max(f2, f1);

                var hv = h_prev[c - 1] + sub;
                if (ev > hv) hv = ev;
                if (f > hv) hv = f;
                if (hv < 0) hv = 0;
                h_curr[c] = hv;
                if (hv > best_score) {
                    best_score = hv;
                    best_end_i = @intCast(r);
                    best_end_j = @intCast(c);
                }
            }
            h_prev = h_curr;
        }
        total_best += best_score;
        ck = @rem(ck * 31 + best_score * 17 + best_end_i * 7 + best_end_j, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_best, ck });
    try writer.interface.flush();
}
