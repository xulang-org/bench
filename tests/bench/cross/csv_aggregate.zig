const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const prefixes = [16][]const u8{
        "tokyo",  "oslo",   "lima",   "cairo", "paris",  "rome",   "zurich", "seoul",
        "bergen", "kyoto",  "milan",  "vienna", "prague", "dublin", "lisbon", "athens",
    };

    var st_bytes: [1024]i64 = undefined;
    var st_off: [64]usize = undefined;
    var st_len: [64]usize = undefined;
    var st_pos: usize = 0;
    for (0..64) |i| {
        const p = prefixes[i & 15];
        st_off[i] = st_pos;
        for (p) |ch| {
            st_bytes[st_pos] = @as(i64, ch);
            st_pos += 1;
        }
        st_bytes[st_pos] = 95;
        st_pos += 1;
        st_bytes[st_pos] = @as(i64, @intCast(48 + (i / 10)));
        st_pos += 1;
        st_bytes[st_pos] = @as(i64, @intCast(48 + (i % 10)));
        st_pos += 1;
        st_len[i] = st_pos - st_off[i];
    }

    const buf = try init.gpa.alloc(i64, 1_600_000);
    defer init.gpa.free(buf);
    var n: usize = 0;
    var digs: [16]i64 = undefined;
    var rng: i64 = 135792468;
    for (0..100000) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const si: usize = @intCast((rng >> 10) & 63);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const temp = @rem(rng, 1999) - 999;
        const off = st_off[si];
        const ln = st_len[si];
        for (0..ln) |k| {
            buf[n] = st_bytes[off + k];
            n += 1;
        }
        buf[n] = 59;
        n += 1;
        var av = temp;
        if (av < 0) {
            buf[n] = 45;
            n += 1;
            av = -av;
        }
        const whole = @divTrunc(av, 10);
        if (whole == 0) {
            buf[n] = 48;
            n += 1;
        } else {
            var w = whole;
            var dc: usize = 0;
            while (w > 0) {
                digs[dc] = 48 + @rem(w, 10);
                dc += 1;
                w = @divTrunc(w, 10);
            }
            var di = dc;
            while (di > 0) {
                di -= 1;
                buf[n] = digs[di];
                n += 1;
            }
        }
        buf[n] = 46;
        n += 1;
        buf[n] = 48 + @rem(av, 10);
        n += 1;
        buf[n] = 10;
        n += 1;
    }

    var first_dot: usize = 0;
    while (first_dot < n and buf[first_dot] != 46) {
        first_dot += 1;
    }
    const orig_frac = buf[first_dot + 1] - 48;

    const CAP: usize = 256;
    const MASK: usize = 255;
    var k_start: [256]isize = undefined;
    var k_len: [256]usize = undefined;
    var st_min: [256]i64 = undefined;
    var st_max: [256]i64 = undefined;
    var st_sum: [256]i64 = undefined;
    var st_cnt: [256]i64 = undefined;
    var occ: [256]usize = undefined;

    var tot_rows: i64 = 0;
    var tot_ck: i64 = 0;
    var rd: i64 = 0;
    while (rd < 10) : (rd += 1) {
        buf[first_dot + 1] = 48 + @rem(orig_frac + rd, 10);
        @memset(&k_start, -1);
        var pos: usize = 0;
        var rows: i64 = 0;
        while (pos < n) {
            const s_start = pos;
            var h: i64 = 0;
            while (buf[pos] != 59) {
                h = (h * 131 + buf[pos]) & 2147483647;
                pos += 1;
            }
            const s_len = pos - s_start;
            pos += 1;
            var neg = false;
            if (buf[pos] == 45) {
                neg = true;
                pos += 1;
            }
            var v: i64 = 0;
            while (buf[pos] != 46) {
                v = v * 10 + (buf[pos] - 48);
                pos += 1;
            }
            pos += 1;
            v = v * 10 + (buf[pos] - 48);
            pos += 1;
            if (neg) v = -v;
            if (pos < n and buf[pos] == 10) pos += 1;
            rows += 1;

            var slot: usize = @as(usize, @intCast(h)) & MASK;
            while (true) {
                const ks = k_start[slot];
                if (ks == -1) {
                    k_start[slot] = @intCast(s_start);
                    k_len[slot] = s_len;
                    st_min[slot] = v;
                    st_max[slot] = v;
                    st_sum[slot] = v;
                    st_cnt[slot] = 1;
                    break;
                }
                if (k_len[slot] == s_len) {
                    const ks_u: usize = @intCast(ks);
                    var eq = true;
                    for (0..s_len) |ci| {
                        if (buf[ks_u + ci] != buf[s_start + ci]) {
                            eq = false;
                            break;
                        }
                    }
                    if (eq) {
                        if (v < st_min[slot]) st_min[slot] = v;
                        if (v > st_max[slot]) st_max[slot] = v;
                        st_sum[slot] += v;
                        st_cnt[slot] += 1;
                        break;
                    }
                }
                slot = (slot + 1) & MASK;
            }
        }

        var occ_len: usize = 0;
        for (0..CAP) |i| {
            if (k_start[i] != -1) {
                occ[occ_len] = i;
                occ_len += 1;
            }
        }
        var i: usize = 1;
        while (i < occ_len) : (i += 1) {
            const key_slot = occ[i];
            var j: isize = @as(isize, @intCast(i)) - 1;
            while (j >= 0) {
                const ju: usize = @intCast(j);
                const a = occ[ju];
                const la = k_len[a];
                const lb = k_len[key_slot];
                const ml = if (la < lb) la else lb;
                var cmp: i32 = 0;
                const ka: usize = @intCast(k_start[a]);
                const kb: usize = @intCast(k_start[key_slot]);
                for (0..ml) |t| {
                    const ba = buf[ka + t];
                    const bb = buf[kb + t];
                    if (ba != bb) {
                        cmp = if (ba < bb) -1 else 1;
                        break;
                    }
                }
                if (cmp == 0) {
                    if (la < lb) {
                        cmp = -1;
                    } else if (la > lb) {
                        cmp = 1;
                    }
                }
                if (cmp > 0) {
                    occ[ju + 1] = occ[ju];
                    j -= 1;
                } else {
                    break;
                }
            }
            occ[@intCast(j + 1)] = key_slot;
        }

        var ck: i64 = 0;
        for (0..occ_len) |idx| {
            const sl = occ[idx];
            var s_mod = @rem(st_sum[sl], 1_000_000_007);
            if (s_mod < 0) s_mod += 1_000_000_007;
            const ii: i64 = @intCast(idx);
            const term = @rem(
                (ii + 1) * 7 + (st_min[sl] + 1000) * 13 + (st_max[sl] + 1000) * 17 + st_cnt[sl] * 19 + s_mod,
                1_000_000_007,
            );
            ck = @rem(ck * 1_000_003 + term, 1_000_000_007);
        }
        tot_rows += rows;
        tot_ck = @rem(tot_ck * 31 + ck, 1_000_000_007);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ tot_rows, tot_ck });
    try writer.interface.flush();
}
