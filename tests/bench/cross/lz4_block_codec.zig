const std = @import("std");

const MOD_V: i64 = 1000000007;

fn lz4Compress(blocks: []const i64, src_off: usize, n: usize, ht: *[4096]i32, comp: []i64) usize {
    for (0..4096) |i| {
        ht[i] = -1;
    }
    var op: usize = 0;
    var ip: usize = 0;
    var anchor: usize = 0;
    const limit = n - 12;
    const mflimit = n - 5;
    while (ip < limit) {
        const p = src_off + ip;
        const seq: i64 = blocks[p] | (blocks[p + 1] << 8) | (blocks[p + 2] << 16) | (blocks[p + 3] << 24);
        const h: usize = @intCast(((seq * 73244475) >> 18) & 4095);
        const ref = ht[h];
        ht[h] = @intCast(ip);
        if (ref >= 0) {
            const ref_u: usize = @intCast(ref);
            if ((ip - ref_u) <= 65535) {
                const rp = src_off + ref_u;
                if (blocks[rp] == blocks[p] and blocks[rp + 1] == blocks[p + 1] and
                    blocks[rp + 2] == blocks[p + 2] and blocks[rp + 3] == blocks[p + 3])
                {
                    var mlen: usize = 4;
                    while (ip + mlen < mflimit and blocks[rp + mlen] == blocks[p + mlen]) {
                        mlen += 1;
                    }
                    const lit_len = ip - anchor;
                    const m_extra = mlen - 4;
                    const tok_lit: i64 = if (lit_len >= 15) 15 else @intCast(lit_len);
                    const tok_m: i64 = if (m_extra >= 15) 15 else @intCast(m_extra);
                    comp[op] = (tok_lit << 4) | tok_m;
                    op += 1;
                    if (lit_len >= 15) {
                        var rem = lit_len - 15;
                        while (rem >= 255) {
                            comp[op] = 255;
                            op += 1;
                            rem -= 255;
                        }
                        comp[op] = @intCast(rem);
                        op += 1;
                    }
                    for (0..lit_len) |j| {
                        comp[op] = blocks[src_off + anchor + j];
                        op += 1;
                    }
                    const off = ip - ref_u;
                    comp[op] = @intCast(off & 255);
                    op += 1;
                    comp[op] = @intCast((off >> 8) & 255);
                    op += 1;
                    if (m_extra >= 15) {
                        var rem = m_extra - 15;
                        while (rem >= 255) {
                            comp[op] = 255;
                            op += 1;
                            rem -= 255;
                        }
                        comp[op] = @intCast(rem);
                        op += 1;
                    }
                    ip += mlen;
                    anchor = ip;
                    continue;
                }
            }
        }
        ip += 1;
    }
    const lit_len = n - anchor;
    const tok_lit: i64 = if (lit_len >= 15) 15 else @intCast(lit_len);
    comp[op] = tok_lit << 4;
    op += 1;
    if (lit_len >= 15) {
        var rem = lit_len - 15;
        while (rem >= 255) {
            comp[op] = 255;
            op += 1;
            rem -= 255;
        }
        comp[op] = @intCast(rem);
        op += 1;
    }
    for (0..lit_len) |j| {
        comp[op] = blocks[src_off + anchor + j];
        op += 1;
    }
    return op;
}

fn lz4Decompress(comp: []const i64, clen: usize, decomp: []i64) void {
    var ip: usize = 0;
    var op: usize = 0;
    while (ip < clen) {
        const tok: usize = @intCast(comp[ip]);
        ip += 1;
        var lit_len: usize = tok >> 4;
        if (lit_len == 15) {
            while (true) {
                const b: usize = @intCast(comp[ip]);
                ip += 1;
                lit_len += b;
                if (b != 255) break;
            }
        }
        for (0..lit_len) |_| {
            decomp[op] = comp[ip];
            op += 1;
            ip += 1;
        }
        if (ip >= clen) break;
        const off: usize = @intCast(comp[ip] | (comp[ip + 1] << 8));
        ip += 2;
        var mlen: usize = (tok & 15) + 4;
        if ((tok & 15) == 15) {
            while (true) {
                const b: usize = @intCast(comp[ip]);
                ip += 1;
                mlen += b;
                if (b != 255) break;
            }
        }
        const mp = op - off;
        for (0..mlen) |j| {
            decomp[op] = decomp[mp + j];
            op += 1;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const blk_len: usize = 32768;
    var rng: i64 = 135724680;
    const phrases = [6][]const u8{
        "{\"level\":\"INFO\",\"service\":\"storage-node\",\"msg\":\"compaction_ok\",\"ms\":",
        "{\"level\":\"WARN\",\"service\":\"rpc-gateway\",\"msg\":\"retry_backoff\",\"ms\":",
        "SELECT region, category, SUM(amount) FROM orders WHERE status = 1; ",
        "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
        "GET /api/v1/users/profile HTTP/1.1\r\nHost: api.xulang.org\r\n\r\n",
        "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
    };

    const blocks = try alloc.alloc(i64, 24 * blk_len);
    defer alloc.free(blocks);
    const src = try alloc.alloc(i64, blk_len + 256);
    defer alloc.free(src);

    for (0..24) |bi| {
        var slen: usize = 0;
        while (slen < blk_len) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const k = @rem(rng, 10);
            if (k < 6) {
                const ps = phrases[@intCast(k)];
                for (ps) |ch| {
                    src[slen] = @intCast(ch);
                    slen += 1;
                }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const v = @rem(rng, 1000);
                src[slen] = 48 + @divTrunc(v, 100);
                src[slen + 1] = 48 + @rem(@divTrunc(v, 10), 10);
                src[slen + 2] = 48 + @rem(v, 10);
                src[slen + 3] = 10;
                slen += 4;
            } else if (k < 8) {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const ch: i64 = 65 + @rem(rng, 26);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const rl: usize = @intCast(12 + @rem(rng, 48));
                for (0..rl) |_| {
                    src[slen] = ch;
                    slen += 1;
                }
            } else {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const rl: usize = @intCast(8 + @rem(rng, 24));
                for (0..rl) |_| {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    src[slen] = 32 + @rem(rng, 95);
                    slen += 1;
                }
            }
        }
        @memcpy(blocks[bi * blk_len .. bi * blk_len + blk_len], src[0..blk_len]);
    }

    var ht: [4096]i32 = undefined;
    const comp = try alloc.alloc(i64, blk_len + 4096);
    defer alloc.free(comp);
    const decomp = try alloc.alloc(i64, blk_len);
    defer alloc.free(decomp);

    var total_comp: i64 = 0;
    var ck: i64 = 0;
    for (0..4) |_| {
        for (0..24) |bi| {
            const clen = lz4Compress(blocks, bi * blk_len, blk_len, &ht, comp);
            lz4Decompress(comp, clen, decomp);
            var h: i64 = @intCast(clen);
            for (0..blk_len) |i| {
                h = @rem(h * 131 + decomp[i], MOD_V);
            }
            total_comp += @intCast(clen);
            ck = @rem(ck * 31 + h, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_comp, ck });
    try writer.interface.flush();
}
