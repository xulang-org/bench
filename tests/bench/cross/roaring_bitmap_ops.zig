const std = @import("std");

const MOD_V: i64 = 1_000_000_007;
const NCHUNKS: usize = 64;
const WORDS: usize = 64;
const ARRAY_MAX: usize = 64;
const NMAPS: usize = 48;

fn bitsToArray(bpool: []const u64, boff: usize, arr: []i64, aoff: usize) usize {
    var cnt: usize = 0;
    var w: usize = 0;
    while (w < WORDS) : (w += 1) {
        var word = bpool[boff + w];
        while (word != 0) {
            const tz: usize = @ctz(word);
            arr[aoff + cnt] = @intCast(w * 64 + tz);
            cnt += 1;
            word &= word - 1;
        }
    }
    return cnt;
}

fn cCopy(kind: []u8, alen: []usize, arr: []i64, bpool: []u64, src: usize, dst: usize) void {
    const k = kind[src];
    kind[dst] = k;
    alen[dst] = alen[src];
    const so = src * 64;
    const doff = dst * 64;
    if (k == 1) {
        const n = alen[src];
        var i: usize = 0;
        while (i < n) : (i += 1) arr[doff + i] = arr[so + i];
    } else if (k == 2) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[doff + w] = bpool[so + w];
    }
}

fn cAnd(kind: []u8, alen: []usize, arr: []i64, bpool: []u64, ia: usize, ib: usize, dst: usize) void {
    const ka = kind[ia];
    const kb = kind[ib];
    if (ka == 0 or kb == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
        return;
    }
    const ao_a = ia * 64;
    const ao_b = ib * 64;
    const ao_d = dst * 64;
    if (ka == 1 and kb == 1) {
        const la = alen[ia];
        const lb = alen[ib];
        var i: usize = 0;
        var j: usize = 0;
        var n: usize = 0;
        while (i < la and j < lb) {
            const va = arr[ao_a + i];
            const vb = arr[ao_b + j];
            if (va < vb) {
                i += 1;
            } else if (va > vb) {
                j += 1;
            } else {
                arr[ao_d + n] = va;
                n += 1;
                i += 1;
                j += 1;
            }
        }
        kind[dst] = if (n == 0) 0 else 1;
        alen[dst] = n;
        return;
    }
    if (ka == 1 and kb == 2) {
        const la = alen[ia];
        var i: usize = 0;
        var n: usize = 0;
        while (i < la) : (i += 1) {
            const v: usize = @intCast(arr[ao_a + i]);
            const sh: u6 = @intCast(v & 63);
            if (((bpool[ao_b + (v >> 6)] >> sh) & 1) != 0) {
                arr[ao_d + n] = @intCast(v);
                n += 1;
            }
        }
        kind[dst] = if (n == 0) 0 else 1;
        alen[dst] = n;
        return;
    }
    if (ka == 2 and kb == 1) {
        const lb = alen[ib];
        var j: usize = 0;
        var n: usize = 0;
        while (j < lb) : (j += 1) {
            const v: usize = @intCast(arr[ao_b + j]);
            const sh: u6 = @intCast(v & 63);
            if (((bpool[ao_a + (v >> 6)] >> sh) & 1) != 0) {
                arr[ao_d + n] = @intCast(v);
                n += 1;
            }
        }
        kind[dst] = if (n == 0) 0 else 1;
        alen[dst] = n;
        return;
    }
    var card: usize = 0;
    var w: usize = 0;
    while (w < WORDS) : (w += 1) {
        const val = bpool[ao_a + w] & bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += @popCount(val);
    }
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bitsToArray(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

fn cOr(kind: []u8, alen: []usize, arr: []i64, bpool: []u64, ia: usize, ib: usize, dst: usize, tmp: []i64) void {
    const ka = kind[ia];
    const kb = kind[ib];
    if (ka == 0) {
        cCopy(kind, alen, arr, bpool, ib, dst);
        return;
    }
    if (kb == 0) {
        cCopy(kind, alen, arr, bpool, ia, dst);
        return;
    }
    const ao_a = ia * 64;
    const ao_b = ib * 64;
    const ao_d = dst * 64;
    if (ka == 1 and kb == 1) {
        const la = alen[ia];
        const lb = alen[ib];
        var i: usize = 0;
        var j: usize = 0;
        var n: usize = 0;
        while (i < la and j < lb) {
            const va = arr[ao_a + i];
            const vb = arr[ao_b + j];
            if (va < vb) {
                tmp[n] = va;
                n += 1;
                i += 1;
            } else if (va > vb) {
                tmp[n] = vb;
                n += 1;
                j += 1;
            } else {
                tmp[n] = va;
                n += 1;
                i += 1;
                j += 1;
            }
        }
        while (i < la) : (i += 1) {
            tmp[n] = arr[ao_a + i];
            n += 1;
        }
        while (j < lb) : (j += 1) {
            tmp[n] = arr[ao_b + j];
            n += 1;
        }
        if (n <= ARRAY_MAX) {
            kind[dst] = 1;
            alen[dst] = n;
            var t: usize = 0;
            while (t < n) : (t += 1) arr[ao_d + t] = tmp[t];
        } else {
            kind[dst] = 2;
            alen[dst] = n;
            var w: usize = 0;
            while (w < WORDS) : (w += 1) bpool[ao_d + w] = 0;
            var t: usize = 0;
            while (t < n) : (t += 1) {
                const v: usize = @intCast(tmp[t]);
                const sh: u6 = @intCast(v & 63);
                bpool[ao_d + (v >> 6)] |= @as(u64, 1) << sh;
            }
        }
        return;
    }
    if (ka == 1 and kb == 2) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_b + w];
        const la = alen[ia];
        var i: usize = 0;
        while (i < la) : (i += 1) {
            const v: usize = @intCast(arr[ao_a + i]);
            const sh: u6 = @intCast(v & 63);
            bpool[ao_d + (v >> 6)] |= @as(u64, 1) << sh;
        }
        var card: usize = 0;
        w = 0;
        while (w < WORDS) : (w += 1) card += @popCount(bpool[ao_d + w]);
        kind[dst] = 2;
        alen[dst] = card;
        return;
    }
    if (ka == 2 and kb == 1) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_a + w];
        const lb = alen[ib];
        var j: usize = 0;
        while (j < lb) : (j += 1) {
            const v: usize = @intCast(arr[ao_b + j]);
            const sh: u6 = @intCast(v & 63);
            bpool[ao_d + (v >> 6)] |= @as(u64, 1) << sh;
        }
        var card: usize = 0;
        w = 0;
        while (w < WORDS) : (w += 1) card += @popCount(bpool[ao_d + w]);
        kind[dst] = 2;
        alen[dst] = card;
        return;
    }
    var card: usize = 0;
    var w: usize = 0;
    while (w < WORDS) : (w += 1) {
        const val = bpool[ao_a + w] | bpool[ao_b + w];
        bpool[ao_d + w] = val;
        card += @popCount(val);
    }
    kind[dst] = 2;
    alen[dst] = card;
}

fn cAndNot(kind: []u8, alen: []usize, arr: []i64, bpool: []u64, ia: usize, ib: usize, dst: usize) void {
    const ka = kind[ia];
    const kb = kind[ib];
    if (ka == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
        return;
    }
    if (kb == 0) {
        cCopy(kind, alen, arr, bpool, ia, dst);
        return;
    }
    const ao_a = ia * 64;
    const ao_b = ib * 64;
    const ao_d = dst * 64;
    if (ka == 1 and kb == 1) {
        const la = alen[ia];
        const lb = alen[ib];
        var i: usize = 0;
        var j: usize = 0;
        var n: usize = 0;
        while (i < la and j < lb) {
            const va = arr[ao_a + i];
            const vb = arr[ao_b + j];
            if (va < vb) {
                arr[ao_d + n] = va;
                n += 1;
                i += 1;
            } else if (va > vb) {
                j += 1;
            } else {
                i += 1;
                j += 1;
            }
        }
        while (i < la) : (i += 1) {
            arr[ao_d + n] = arr[ao_a + i];
            n += 1;
        }
        kind[dst] = if (n == 0) 0 else 1;
        alen[dst] = n;
        return;
    }
    if (ka == 1 and kb == 2) {
        const la = alen[ia];
        var i: usize = 0;
        var n: usize = 0;
        while (i < la) : (i += 1) {
            const v: usize = @intCast(arr[ao_a + i]);
            const sh: u6 = @intCast(v & 63);
            if (((bpool[ao_b + (v >> 6)] >> sh) & 1) == 0) {
                arr[ao_d + n] = @intCast(v);
                n += 1;
            }
        }
        kind[dst] = if (n == 0) 0 else 1;
        alen[dst] = n;
        return;
    }
    var card: usize = 0;
    if (ka == 2 and kb == 1) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_a + w];
        const lb = alen[ib];
        var j: usize = 0;
        while (j < lb) : (j += 1) {
            const v: usize = @intCast(arr[ao_b + j]);
            const sh: u6 = @intCast(v & 63);
            bpool[ao_d + (v >> 6)] &= ~(@as(u64, 1) << sh);
        }
        w = 0;
        while (w < WORDS) : (w += 1) card += @popCount(bpool[ao_d + w]);
    } else {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) {
            const val = bpool[ao_a + w] & ~bpool[ao_b + w];
            bpool[ao_d + w] = val;
            card += @popCount(val);
        }
    }
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bitsToArray(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

fn cXor(kind: []u8, alen: []usize, arr: []i64, bpool: []u64, ia: usize, ib: usize, dst: usize, tmp: []i64) void {
    const ka = kind[ia];
    const kb = kind[ib];
    if (ka == 0) {
        cCopy(kind, alen, arr, bpool, ib, dst);
        return;
    }
    if (kb == 0) {
        cCopy(kind, alen, arr, bpool, ia, dst);
        return;
    }
    const ao_a = ia * 64;
    const ao_b = ib * 64;
    const ao_d = dst * 64;
    if (ka == 1 and kb == 1) {
        const la = alen[ia];
        const lb = alen[ib];
        var i: usize = 0;
        var j: usize = 0;
        var n: usize = 0;
        while (i < la and j < lb) {
            const va = arr[ao_a + i];
            const vb = arr[ao_b + j];
            if (va < vb) {
                tmp[n] = va;
                n += 1;
                i += 1;
            } else if (va > vb) {
                tmp[n] = vb;
                n += 1;
                j += 1;
            } else {
                i += 1;
                j += 1;
            }
        }
        while (i < la) : (i += 1) {
            tmp[n] = arr[ao_a + i];
            n += 1;
        }
        while (j < lb) : (j += 1) {
            tmp[n] = arr[ao_b + j];
            n += 1;
        }
        if (n == 0) {
            kind[dst] = 0;
            alen[dst] = 0;
        } else if (n <= ARRAY_MAX) {
            kind[dst] = 1;
            alen[dst] = n;
            var t: usize = 0;
            while (t < n) : (t += 1) arr[ao_d + t] = tmp[t];
        } else {
            kind[dst] = 2;
            alen[dst] = n;
            var w: usize = 0;
            while (w < WORDS) : (w += 1) bpool[ao_d + w] = 0;
            var t: usize = 0;
            while (t < n) : (t += 1) {
                const v: usize = @intCast(tmp[t]);
                const sh: u6 = @intCast(v & 63);
                bpool[ao_d + (v >> 6)] |= @as(u64, 1) << sh;
            }
        }
        return;
    }
    if (ka == 1 and kb == 2) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_b + w];
        const la = alen[ia];
        var i: usize = 0;
        while (i < la) : (i += 1) {
            const v: usize = @intCast(arr[ao_a + i]);
            const sh: u6 = @intCast(v & 63);
            bpool[ao_d + (v >> 6)] ^= @as(u64, 1) << sh;
        }
    } else if (ka == 2 and kb == 1) {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_a + w];
        const lb = alen[ib];
        var j: usize = 0;
        while (j < lb) : (j += 1) {
            const v: usize = @intCast(arr[ao_b + j]);
            const sh: u6 = @intCast(v & 63);
            bpool[ao_d + (v >> 6)] ^= @as(u64, 1) << sh;
        }
    } else {
        var w: usize = 0;
        while (w < WORDS) : (w += 1) bpool[ao_d + w] = bpool[ao_a + w] ^ bpool[ao_b + w];
    }
    var card: usize = 0;
    var w: usize = 0;
    while (w < WORDS) : (w += 1) card += @popCount(bpool[ao_d + w]);
    if (card == 0) {
        kind[dst] = 0;
        alen[dst] = 0;
    } else if (card <= ARRAY_MAX) {
        kind[dst] = 1;
        alen[dst] = bitsToArray(bpool, ao_d, arr, ao_d);
    } else {
        kind[dst] = 2;
        alen[dst] = card;
    }
}

fn cRank(kind: []const u8, alen: []const usize, arr: []const i64, bpool: []const u64, idx: usize, limit: i64) i64 {
    const k = kind[idx];
    if (k == 0) return 0;
    const off = idx * 64;
    if (k == 1) {
        var lo: usize = 0;
        var hi: usize = alen[idx];
        while (lo < hi) {
            const mid = (lo + hi) >> 1;
            if (arr[off + mid] <= limit) {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        return @intCast(lo);
    }
    const full_w: usize = @intCast(limit >> 6);
    const rem: u6 = @intCast(limit & 63);
    var r: i64 = 0;
    var w: usize = 0;
    while (w < full_w) : (w += 1) r += @popCount(bpool[off + w]);
    const mask: u64 = if (rem == 63) ~@as(u64, 0) else (@as(u64, 1) << (rem + 1)) - 1;
    r += @popCount(bpool[off + full_w] & mask);
    return r;
}

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const n_slots: usize = NMAPS * NCHUNKS + 2;
    const res1: usize = NMAPS * NCHUNKS;
    const res2: usize = res1 + 1;

    const kind = try alloc.alloc(u8, n_slots);
    defer alloc.free(kind);
    @memset(kind, 0);
    const alen = try alloc.alloc(usize, n_slots);
    defer alloc.free(alen);
    @memset(alen, 0);
    const arr = try alloc.alloc(i64, n_slots * 64);
    defer alloc.free(arr);
    @memset(arr, 0);
    const bpool = try alloc.alloc(u64, n_slots * 64);
    defer alloc.free(bpool);
    @memset(bpool, 0);
    var tmp: [128]i64 = undefined;

    var rng: i64 = 76543219;
    var bi: usize = 0;
    while (bi < NMAPS) : (bi += 1) {
        var c: usize = 0;
        while (c < NCHUNKS) : (c += 1) {
            const slot = bi * NCHUNKS + c;
            const soff = slot * 64;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const mode = @rem(@as(i64, @intCast(bi + c)) + (rng >> 12), 5);
            if (mode == 0) {
                kind[slot] = 0;
                alen[slot] = 0;
            } else if (mode == 1 or mode == 2) {
                const cnt: i64 = 12 + @rem(rng >> 4, 45);
                var k: i64 = 0;
                while (k < cnt) : (k += 1) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    const v: usize = @intCast((rng >> 8) & 4095);
                    const sh: u6 = @intCast(v & 63);
                    bpool[soff + (v >> 6)] |= @as(u64, 1) << sh;
                }
                kind[slot] = 1;
                alen[slot] = bitsToArray(bpool, soff, arr, soff);
            } else {
                const cnt: i64 = 180 + @rem(rng >> 4, 1020);
                var card: usize = 0;
                var k: i64 = 0;
                while (k < cnt) : (k += 1) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    const v: usize = @intCast((rng >> 8) & 4095);
                    const w = v >> 6;
                    const sh: u6 = @intCast(v & 63);
                    const m = @as(u64, 1) << sh;
                    if ((bpool[soff + w] & m) == 0) {
                        bpool[soff + w] |= m;
                        card += 1;
                    }
                }
                if (card <= ARRAY_MAX) {
                    kind[slot] = 1;
                    alen[slot] = bitsToArray(bpool, soff, arr, soff);
                } else {
                    kind[slot] = 2;
                    alen[slot] = card;
                }
            }
        }
    }

    var total_card: i64 = 0;
    var ck: i64 = 0;
    var q: usize = 0;
    while (q < 600) : (q += 1) {
        const a = (q * 7 + 3) % NMAPS;
        const b = (q * 13 + 11) % NMAPS;
        const c_idx = (q * 19 + 5) % NMAPS;
        const op = q & 3;
        const limit_val: i64 = (@as(i64, @intCast(q)) * 4093 + 127) & 4095;
        var q_card: i64 = 0;
        var q_rank: i64 = 0;
        var q_kinds: i64 = 0;
        var ch: usize = 0;
        while (ch < NCHUNKS) : (ch += 1) {
            const sa = a * NCHUNKS + ch;
            const sb = b * NCHUNKS + ch;
            if (op == 0) {
                cAnd(kind, alen, arr, bpool, sa, sb, res1);
            } else if (op == 1) {
                cOr(kind, alen, arr, bpool, sa, sb, res1, &tmp);
            } else if (op == 2) {
                cAndNot(kind, alen, arr, bpool, sa, sb, res1);
            } else {
                cXor(kind, alen, arr, bpool, sa, sb, res1, &tmp);
            }
            var out_slot = res1;
            if ((q & 1) == 0) {
                const sc = c_idx * NCHUNKS + ch;
                cAnd(kind, alen, arr, bpool, res1, sc, res2);
                out_slot = res2;
            }
            q_card += @intCast(alen[out_slot]);
            q_rank += cRank(kind, alen, arr, bpool, out_slot, limit_val);
            q_kinds = @rem(q_kinds * 3 + @as(i64, kind[out_slot]), 997);
        }
        total_card += q_card;
        ck = @rem(ck * 31 + q_card * 17 + q_rank * 7 + q_kinds, MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_card, ck });
    try writer.interface.flush();
}
