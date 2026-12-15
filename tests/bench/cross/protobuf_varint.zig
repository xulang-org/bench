const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn putUvarint(alloc: std.mem.Allocator, buf: *std.ArrayList(i64), val: i64) !void {
    var v: u64 = @bitCast(val);
    while (v >= 128) {
        try buf.append(alloc, @bitCast((v & 127) | 128));
        v >>= 7;
    }
    try buf.append(alloc, @bitCast(v & 127));
}

fn zigzagEnc(v: i64) i64 {
    if (v >= 0) return @bitCast(@as(u64, @bitCast(v)) << 1);
    return @bitCast((@as(u64, @bitCast(-v)) << 1) - 1);
}

fn zigzagDec(u: i64) i64 {
    const uu: u64 = @bitCast(u);
    if ((uu & 1) == 0) return @bitCast(uu >> 1);
    return -@as(i64, @bitCast((uu >> 1) + 1));
}

fn pushStrBytes(alloc: std.mem.Allocator, buf: *std.ArrayList(i64), s: []const u8) !void {
    for (s) |ch| {
        try buf.append(alloc, @intCast(ch));
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const symbols = [8][]const u8{ "BTC-USD", "ETH-EUR", "SOL-JPY", "XU-USD", "NVDA", "AAPL", "GOOG", "MSFT" };
    const tags = [8][]const u8{ "fast", "batch", "edge", "core", "prod", "canary", "blue", "green" };

    var buf: std.ArrayList(i64) = .empty;
    defer buf.deinit(alloc);
    try buf.ensureTotalCapacity(alloc, 32768);

    var meta: std.ArrayList(i64) = .empty;
    defer meta.deinit(alloc);
    try meta.ensureTotalCapacity(alloc, 64);

    var packed_buf: std.ArrayList(i64) = .empty;
    defer packed_buf.deinit(alloc);
    try packed_buf.ensureTotalCapacity(alloc, 32);

    var msg: std.ArrayList(i64) = .empty;
    defer msg.deinit(alloc);
    try msg.ensureTotalCapacity(alloc, 128);

    var qs: [8]i64 = undefined;

    var rng: i64 = 314159265;
    var total_wire: i64 = 0;
    var ck: i64 = 0;

    var batch: i64 = 0;
    while (batch < 400) : (batch += 1) {
        buf.clearRetainingCapacity();
        var i: i64 = 0;
        while (i < 500) : (i += 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const order_id = (batch * 500 + i + 1) * 131 + (rng & 1023);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const price_delta = @rem(rng, 200001) - 100000;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const sym = symbols[@as(usize, @intCast(rng & 7))];
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const qcnt: usize = @intCast(4 + (rng & 3));
            for (0..qcnt) |qi| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                qs[qi] = 1 + @rem(rng, 5000);
            }
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const reg_id = 1 + (rng & 31);
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const lat_us = @rem(rng, 10001) - 5000;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const tag = tags[@as(usize, @intCast(rng & 7))];

            meta.clearRetainingCapacity();
            try putUvarint(alloc, &meta, (1 << 3) | 0);
            try putUvarint(alloc, &meta, reg_id);
            try putUvarint(alloc, &meta, (2 << 3) | 0);
            try putUvarint(alloc, &meta, zigzagEnc(lat_us));
            try putUvarint(alloc, &meta, (3 << 3) | 2);
            try putUvarint(alloc, &meta, @intCast(tag.len));
            try pushStrBytes(alloc, &meta, tag);

            packed_buf.clearRetainingCapacity();
            for (0..qcnt) |qi| {
                try putUvarint(alloc, &packed_buf, qs[qi]);
            }

            msg.clearRetainingCapacity();
            try putUvarint(alloc, &msg, (1 << 3) | 0);
            try putUvarint(alloc, &msg, order_id);
            try putUvarint(alloc, &msg, (2 << 3) | 0);
            try putUvarint(alloc, &msg, zigzagEnc(price_delta));
            try putUvarint(alloc, &msg, (3 << 3) | 2);
            try putUvarint(alloc, &msg, @intCast(sym.len));
            try pushStrBytes(alloc, &msg, sym);
            try putUvarint(alloc, &msg, (4 << 3) | 2);
            try putUvarint(alloc, &msg, @intCast(packed_buf.items.len));
            try msg.appendSlice(alloc, packed_buf.items);
            try putUvarint(alloc, &msg, (5 << 3) | 2);
            try putUvarint(alloc, &msg, @intCast(meta.items.len));
            try msg.appendSlice(alloc, meta.items);

            try putUvarint(alloc, &buf, @intCast(msg.items.len));
            try buf.appendSlice(alloc, msg.items);
        }

        total_wire += @intCast(buf.items.len);
        const bd = buf.items;
        var pos: usize = 0;
        const blen = bd.len;
        while (pos < blen) {
            var mlen: i64 = 0;
            var sh: u6 = 0;
            while (true) {
                const b = bd[pos];
                pos += 1;
                mlen |= (b & 127) << sh;
                if ((b & 128) == 0) break;
                sh += 7;
            }
            const end = pos + @as(usize, @intCast(mlen));
            var oid: i64 = 0;
            var pdelta: i64 = 0;
            var sym_sum: i64 = 0;
            var q_sum: i64 = 0;
            var reg: i64 = 0;
            var lat: i64 = 0;
            var tlen: i64 = 0;
            while (pos < end) {
                var tag_w: i64 = 0;
                sh = 0;
                while (true) {
                    const b = bd[pos];
                    pos += 1;
                    tag_w |= (b & 127) << sh;
                    if ((b & 128) == 0) break;
                    sh += 7;
                }
                const fnum = tag_w >> 3;
                const wtype = tag_w & 7;
                if (wtype == 0) {
                    var val: i64 = 0;
                    sh = 0;
                    while (true) {
                        const b = bd[pos];
                        pos += 1;
                        val |= (b & 127) << sh;
                        if ((b & 128) == 0) break;
                        sh += 7;
                    }
                    if (fnum == 1) {
                        oid = val;
                    } else if (fnum == 2) {
                        pdelta = zigzagDec(val);
                    }
                } else if (wtype == 2) {
                    var ln: i64 = 0;
                    sh = 0;
                    while (true) {
                        const b = bd[pos];
                        pos += 1;
                        ln |= (b & 127) << sh;
                        if ((b & 128) == 0) break;
                        sh += 7;
                    }
                    const sub_end = pos + @as(usize, @intCast(ln));
                    if (fnum == 3) {
                        while (pos < sub_end) {
                            sym_sum += bd[pos];
                            pos += 1;
                        }
                    } else if (fnum == 4) {
                        while (pos < sub_end) {
                            var qv: i64 = 0;
                            sh = 0;
                            while (true) {
                                const b = bd[pos];
                                pos += 1;
                                qv |= (b & 127) << sh;
                                if ((b & 128) == 0) break;
                                sh += 7;
                            }
                            q_sum += qv;
                        }
                    } else if (fnum == 5) {
                        while (pos < sub_end) {
                            var mtag: i64 = 0;
                            sh = 0;
                            while (true) {
                                const b = bd[pos];
                                pos += 1;
                                mtag |= (b & 127) << sh;
                                if ((b & 128) == 0) break;
                                sh += 7;
                            }
                            const mf = mtag >> 3;
                            const mw = mtag & 7;
                            if (mw == 0) {
                                var mv: i64 = 0;
                                sh = 0;
                                while (true) {
                                    const b = bd[pos];
                                    pos += 1;
                                    mv |= (b & 127) << sh;
                                    if ((b & 128) == 0) break;
                                    sh += 7;
                                }
                                if (mf == 1) {
                                    reg = mv;
                                } else if (mf == 2) {
                                    lat = zigzagDec(mv);
                                }
                            } else if (mw == 2) {
                                var sln: i64 = 0;
                                sh = 0;
                                while (true) {
                                    const b = bd[pos];
                                    pos += 1;
                                    sln |= (b & 127) << sh;
                                    if ((b & 128) == 0) break;
                                    sh += 7;
                                }
                                if (mf == 3) tlen = sln;
                                pos += @as(usize, @intCast(sln));
                            }
                        }
                    } else {
                        pos = sub_end;
                    }
                }
            }
            var row = @rem(oid + pdelta + sym_sum + q_sum + reg * 13 + lat + tlen * 7, MOD_V);
            if (row < 0) row += MOD_V;
            ck = @rem(ck * 31 + row, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_wire, ck });
    try writer.interface.flush();
}
