const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn crc32Slice(crc_tbl: *const [256]i64, buf: []const i64, start: usize, length: usize) i64 {
    const mask32: i64 = 4294967295;
    var c: i64 = mask32;
    for (buf[start .. start + length]) |b| {
        const idx: usize = @intCast((c ^ b) & 255);
        c = crc_tbl[idx] ^ (c >> 8);
    }
    return c ^ mask32;
}

fn kvPut(kv_key: []i64, kv_val: []i64, k: i64, v: i64) void {
    const kv_mask: i64 = 8191;
    var slot: usize = @intCast(((k *% 2654435761) >> 16) & kv_mask);
    var first_tomb: i32 = -1;
    while (true) {
        const cur = kv_key[slot];
        if (cur == k) {
            kv_val[slot] = v;
            return;
        }
        if (cur == -1) {
            const dst: usize = if (first_tomb != -1) @intCast(first_tomb) else slot;
            kv_key[dst] = k;
            kv_val[dst] = v;
            return;
        }
        if (cur == -2 and first_tomb == -1) {
            first_tomb = @intCast(slot);
        }
        slot = (slot + 1) & 8191;
    }
}

fn kvDel(kv_key: []i64, kv_val: []i64, k: i64) void {
    const kv_mask: i64 = 8191;
    var slot: usize = @intCast(((k *% 2654435761) >> 16) & kv_mask);
    while (true) {
        const cur = kv_key[slot];
        if (cur == -1) return;
        if (cur == k) {
            kv_key[slot] = -2;
            kv_val[slot] = 0;
            return;
        }
        slot = (slot + 1) & 8191;
    }
}

fn kvGet(kv_key: []const i64, kv_val: []const i64, k: i64) i64 {
    const kv_mask: i64 = 8191;
    var slot: usize = @intCast(((k *% 2654435761) >> 16) & kv_mask);
    while (true) {
        const cur = kv_key[slot];
        if (cur == -1) return -1;
        if (cur == k) return kv_val[slot];
        slot = (slot + 1) & 8191;
    }
}

pub fn main(init: std.process.Init) !void {
    const poly: i64 = 3988292384;
    var crc_tbl: [256]i64 = undefined;
    for (0..256) |i| {
        var c: i64 = @intCast(i);
        for (0..8) |_| {
            if ((c & 1) != 0) {
                c = poly ^ (c >> 1);
            } else {
                c = c >> 1;
            }
        }
        crc_tbl[i] = c;
    }

    const kv_cap: usize = 8192;
    const kv_key = try init.gpa.alloc(i64, kv_cap);
    defer init.gpa.free(kv_key);
    const kv_val = try init.gpa.alloc(i64, kv_cap);
    defer init.gpa.free(kv_val);
    @memset(kv_key, -1);
    @memset(kv_val, 0);

    const buf = try init.gpa.alloc(i64, 180000);
    defer init.gpa.free(buf);

    var rng: i64 = 999888777;
    var lsn: i64 = 1;
    var replayed: i64 = 0;
    var ck: i64 = 0;

    for (0..40) |seg| {
        var blen: usize = 0;
        for (0..3000) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const op: i64 = if (@rem(rng, 6) == 0) 2 else 1;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const key: i64 = @rem(rng, 4096);
            var vlen: i64 = 0;
            if (op == 1) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                vlen = 8 + @rem(rng, 32);
            }
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const seed: i64 = (rng >> 4) & 255;

            const rec_start = blen;
            buf[blen] = 87;
            buf[blen + 1] = 76;
            buf[blen + 2] = op;
            buf[blen + 3] = (lsn ^ key) & 255;
            buf[blen + 4] = lsn & 255;
            buf[blen + 5] = (lsn >> 8) & 255;
            buf[blen + 6] = (lsn >> 16) & 255;
            buf[blen + 7] = (lsn >> 24) & 255;
            buf[blen + 8] = key & 255;
            buf[blen + 9] = (key >> 8) & 255;
            buf[blen + 10] = (key >> 16) & 255;
            buf[blen + 11] = (key >> 24) & 255;
            buf[blen + 12] = vlen & 255;
            buf[blen + 13] = (vlen >> 8) & 255;
            blen += 14;
            const vl: usize = @intCast(vlen);
            for (0..vl) |j| {
                buf[blen] = (seed + @as(i64, @intCast(j)) * 13 + lsn) & 255;
                blen += 1;
            }
            const crc = crc32Slice(&crc_tbl, buf, rec_start, 14 + vl);
            buf[blen] = crc & 255;
            buf[blen + 1] = (crc >> 8) & 255;
            buf[blen + 2] = (crc >> 16) & 255;
            buf[blen + 3] = (crc >> 24) & 255;
            blen += 4;
            lsn += 1;
        }

        if ((seg % 4) == 3) {
            blen -= 7;
        } else if ((seg % 5) == 4) {
            buf[blen - 2] ^= 1;
        }

        var pos: usize = 0;
        var seg_rep: i64 = 0;
        var early: i64 = 0;
        while (pos < blen) {
            if (pos + 18 > blen) {
                early = 1;
                break;
            }
            if (buf[pos] != 87 or buf[pos + 1] != 76) {
                early = 1;
                break;
            }
            const op = buf[pos + 2];
            if (op != 1 and op != 2) {
                early = 1;
                break;
            }
            const vlen: usize = @intCast(buf[pos + 12] | (buf[pos + 13] << 8));
            if (pos + 18 + vlen > blen) {
                early = 1;
                break;
            }
            const stored = buf[pos + 14 + vlen] |
                (buf[pos + 15 + vlen] << 8) |
                (buf[pos + 16 + vlen] << 16) |
                (buf[pos + 17 + vlen] << 24);
            const calc = crc32Slice(&crc_tbl, buf, pos, 14 + vlen);
            if (calc != stored) {
                early = 1;
                break;
            }
            const key = buf[pos + 8] | (buf[pos + 9] << 8) | (buf[pos + 10] << 16) | (buf[pos + 11] << 24);
            if (op == 1) {
                var vh: i64 = 0;
                for (0..vlen) |j| {
                    vh = @rem(vh * 131 + buf[pos + 14 + j], MOD_V);
                }
                kvPut(kv_key, kv_val, key, vh);
            } else {
                kvDel(kv_key, kv_val, key);
            }
            seg_rep += 1;
            pos += 18 + vlen;
        }
        replayed += seg_rep;
        ck = @rem(ck * 37 + @as(i64, @intCast(seg)) * 1009 + seg_rep * 17 + early, MOD_V);
    }

    var k: i64 = 0;
    while (k < 4096) : (k += 1) {
        const v = kvGet(kv_key, kv_val, k);
        if (v >= 0) {
            ck = @rem(ck * 31 + k * 97 + v, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ replayed, ck });
    try writer.interface.flush();
}
