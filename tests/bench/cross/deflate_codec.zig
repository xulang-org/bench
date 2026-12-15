const std = @import("std");

fn revBits(val: i64, nbits: usize) i64 {
    var v = val;
    var r: i64 = 0;
    for (0..nbits) |_| {
        r = (r << 1) | (v & 1);
        v >>= 1;
    }
    return r;
}

fn putBits(out: []i64, out_len: *usize, bit_buf: *i64, bit_cnt: *i64, code: i64, nbits: i64) void {
    var bb = bit_buf.* | (code << @as(u6, @intCast(bit_cnt.*)));
    var bc = bit_cnt.* + nbits;
    while (bc >= 8) {
        out[out_len.*] = bb & 255;
        out_len.* += 1;
        bb >>= 8;
        bc -= 8;
    }
    bit_buf.* = bb;
    bit_cnt.* = bc;
}

fn getBits(inp: []const i64, inp_len: usize, byte_pos: *usize, bit_buf: *i64, bit_cnt: *i64, nbits: i64) i64 {
    while (bit_cnt.* < nbits) {
        const b: i64 = if (byte_pos.* < inp_len) blk: {
            const val = inp[byte_pos.*];
            byte_pos.* += 1;
            break :blk val;
        } else 0;
        bit_buf.* |= b << @as(u6, @intCast(bit_cnt.*));
        bit_cnt.* += 8;
    }
    const mask: i64 = (@as(i64, 1) << @as(u6, @intCast(nbits))) - 1;
    const res = bit_buf.* & mask;
    bit_buf.* >>= @as(u6, @intCast(nbits));
    bit_cnt.* -= nbits;
    return res;
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1_000_000_007;
    const blk_size: usize = 16384;
    const n_blocks: usize = 16;
    const ht_size: usize = 4096;
    const max_chain: usize = 16;

    var sym_code: [288]i64 = undefined;
    var sym_len: [288]i64 = undefined;
    for (0..288) |su| {
        const s: i64 = @intCast(su);
        if (s <= 143) {
            sym_code[su] = revBits(48 + s, 8);
            sym_len[su] = 8;
        } else if (s <= 255) {
            sym_code[su] = revBits(400 + (s - 144), 9);
            sym_len[su] = 9;
        } else if (s <= 279) {
            sym_code[su] = revBits(s - 256, 7);
            sym_len[su] = 7;
        } else {
            sym_code[su] = revBits(192 + (s - 280), 8);
            sym_len[su] = 8;
        }
    }

    const len_base = [29]i64{ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 };
    const len_extra = [29]i64{ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 };
    const dist_base = [30]i64{ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 };
    const dist_extra = [30]i64{ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 };

    var dec_lut: [512]i64 = @splat(-1);
    for (0..288) |su| {
        const s: i64 = @intCast(su);
        const nb = sym_len[su];
        const rc = sym_code[su];
        const step: usize = @as(usize, 1) << @as(u6, @intCast(nb));
        var v: usize = @intCast(rc);
        while (v < 512) : (v += step) {
            dec_lut[v] = (s << 4) | nb;
        }
    }

    const src = try init.gpa.alloc(i64, blk_size);
    defer init.gpa.free(src);
    const dec = try init.gpa.alloc(i64, blk_size);
    defer init.gpa.free(dec);
    const enc = try init.gpa.alloc(i64, blk_size * 2);
    defer init.gpa.free(enc);
    const head = try init.gpa.alloc(i32, ht_size);
    defer init.gpa.free(head);
    const prev = try init.gpa.alloc(i32, blk_size);
    defer init.gpa.free(prev);

    var rng: i64 = 11223344;
    var total_bits: i64 = 0;
    var ck: i64 = 0;

    for (0..4) |pass| {
        for (0..n_blocks) |bi| {
            for (0..blk_size) |i| {
                if ((i & 63) < 40) {
                    var v: i64 = @intCast(97 + ((i + bi * 3 + pass) % 24));
                    if ((i & 7) == 0) v = 32;
                    if ((i & 15) == 15) v = 58;
                    src[i] = v;
                } else {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    src[i] = (rng >> 8) & 127;
                }
            }
            @memset(head, -1);
            var enc_len: usize = 0;
            var bit_buf: i64 = 0;
            var bit_cnt: i64 = 0;
            var pos: usize = 0;

            while (pos < blk_size) {
                var best_len: usize = 0;
                var best_dist: usize = 0;
                if (pos + 3 <= blk_size) {
                    const h: usize = @intCast((((src[pos] * 31 + src[pos + 1]) * 31 + src[pos + 2]) & 4095));
                    var cand = head[h];
                    prev[pos] = cand;
                    head[h] = @intCast(pos);
                    var steps: usize = 0;
                    while (cand >= 0 and steps < max_chain) {
                        const cu: usize = @intCast(cand);
                        const dist = pos - cu;
                        if (dist > 0 and dist <= 32768) {
                            var ml: usize = 0;
                            var max_l = blk_size - pos;
                            if (max_l > 258) max_l = 258;
                            while (ml < max_l and src[cu + ml] == src[pos + ml]) {
                                ml += 1;
                            }
                            if (ml >= 3 and ml > best_len) {
                                best_len = ml;
                                best_dist = dist;
                                if (best_len == 258) break;
                            }
                        }
                        cand = prev[cu];
                        steps += 1;
                    }
                }
                if (best_len >= 3) {
                    const bl_i64: i64 = @intCast(best_len);
                    const bd_i64: i64 = @intCast(best_dist);
                    var li: usize = 0;
                    while (li < 28 and len_base[li + 1] <= bl_i64) li += 1;
                    const lsym = 257 + li;
                    putBits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[lsym], sym_len[lsym]);
                    if (len_extra[li] > 0) {
                        putBits(enc, &enc_len, &bit_buf, &bit_cnt, bl_i64 - len_base[li], len_extra[li]);
                    }
                    var di: usize = 0;
                    while (di < 29 and dist_base[di + 1] <= bd_i64) di += 1;
                    putBits(enc, &enc_len, &bit_buf, &bit_cnt, revBits(@intCast(di), 5), 5);
                    if (dist_extra[di] > 0) {
                        putBits(enc, &enc_len, &bit_buf, &bit_cnt, bd_i64 - dist_base[di], dist_extra[di]);
                    }
                    const end_pos = pos + best_len;
                    var p2 = pos + 1;
                    while (p2 < end_pos and p2 + 3 <= blk_size) : (p2 += 1) {
                        const h2: usize = @intCast((((src[p2] * 31 + src[p2 + 1]) * 31 + src[p2 + 2]) & 4095));
                        prev[p2] = head[h2];
                        head[h2] = @intCast(p2);
                    }
                    pos = end_pos;
                } else {
                    const lit: usize = @intCast(src[pos]);
                    pos += 1;
                    putBits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[lit], sym_len[lit]);
                }
            }
            putBits(enc, &enc_len, &bit_buf, &bit_cnt, sym_code[256], sym_len[256]);
            total_bits += @as(i64, @intCast(enc_len)) * 8 + bit_cnt;
            if (bit_cnt > 0) {
                enc[enc_len] = bit_buf & 255;
                enc_len += 1;
            }

            var byte_pos: usize = 0;
            const elen = enc_len;
            bit_buf = 0;
            bit_cnt = 0;
            var dpos: usize = 0;
            while (true) {
                while (bit_cnt < 9 and byte_pos < elen) {
                    bit_buf |= enc[byte_pos] << @as(u6, @intCast(bit_cnt));
                    byte_pos += 1;
                    bit_cnt += 8;
                }
                const entry = dec_lut[@intCast(bit_buf & 511)];
                const sym = entry >> 4;
                const nb = entry & 15;
                bit_buf >>= @as(u6, @intCast(nb));
                bit_cnt -= nb;
                if (sym < 256) {
                    dec[dpos] = sym;
                    dpos += 1;
                } else if (sym == 256) {
                    break;
                } else {
                    const li: usize = @intCast(sym - 257);
                    var mlen = len_base[li];
                    if (len_extra[li] > 0) {
                        mlen += getBits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, len_extra[li]);
                    }
                    const di: usize = @intCast(revBits(getBits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, 5), 5));
                    var mdist = dist_base[di];
                    if (dist_extra[di] > 0) {
                        mdist += getBits(enc, elen, &byte_pos, &bit_buf, &bit_cnt, dist_extra[di]);
                    }
                    const mdist_u: usize = @intCast(mdist);
                    const mlen_u: usize = @intCast(mlen);
                    for (0..mlen_u) |_| {
                        dec[dpos] = dec[dpos - mdist_u];
                        dpos += 1;
                    }
                }
            }
            if (dpos != blk_size) std.process.exit(1);
            var h_blk: i64 = @intCast(elen);
            for (0..blk_size) |i| {
                if (dec[i] != src[i]) std.process.exit(1);
                if ((i & 7) == 0) h_blk = @rem(h_blk * 131 + dec[i], mod_v);
            }
            ck = @rem(ck * 31 + h_blk, mod_v);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_bits, ck });
    try writer.interface.flush();
}
