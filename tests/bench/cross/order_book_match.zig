const std = @import("std");

const MOD_V: i64 = 1_000_000_007;
const PMAX: usize = 2048;
const MAX_ORD: usize = 262144;

const OrderBook = struct {
    b_head: [PMAX]i32 = @splat(-1),
    b_tail: [PMAX]i32 = @splat(-1),
    a_head: [PMAX]i32 = @splat(-1),
    a_tail: [PMAX]i32 = @splat(-1),
    o_side: [MAX_ORD]i32 = @splat(0),
    o_px: [MAX_ORD]i32 = @splat(0),
    o_qty: [MAX_ORD]i64 = @splat(0),
    o_act: [MAX_ORD]i32 = @splat(0),
    o_prev: [MAX_ORD]i32 = @splat(-1),
    o_next: [MAX_ORD]i32 = @splat(-1),

    fn pushBook(self: *OrderBook, head: *[PMAX]i32, tail: *[PMAX]i32, px: i32, oid: i32) void {
        const pxu: usize = @intCast(px);
        const oidu: usize = @intCast(oid);
        const t = tail[pxu];
        self.o_prev[oidu] = t;
        self.o_next[oidu] = -1;
        if (t != -1) {
            self.o_next[@intCast(t)] = oid;
        } else {
            head[pxu] = oid;
        }
        tail[pxu] = oid;
    }

    fn unlinkBook(self: *OrderBook, head: *[PMAX]i32, tail: *[PMAX]i32, px: i32, oid: i32) void {
        const pxu: usize = @intCast(px);
        const oidu: usize = @intCast(oid);
        const pr = self.o_prev[oidu];
        const nx = self.o_next[oidu];
        if (pr != -1) {
            self.o_next[@intCast(pr)] = nx;
        } else {
            head[pxu] = nx;
        }
        if (nx != -1) {
            self.o_prev[@intCast(nx)] = pr;
        } else {
            tail[pxu] = pr;
        }
        self.o_prev[oidu] = -1;
        self.o_next[oidu] = -1;
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const ob = try alloc.create(OrderBook);
    defer alloc.destroy(ob);
    ob.* = .{};

    var rng: i64 = 70707070;
    var best_bid: i32 = -1;
    var best_ask: i32 = @intCast(PMAX);
    var next_id: i32 = 0;
    var trades: i64 = 0;
    var cancels: i64 = 0;
    var ck: i64 = 0;

    for (0..250000) |_| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const r = @rem(rng, 10);
        if (r < 2 and next_id > 0) {
            const win: i64 = if (next_id < 4096) next_id else 4096;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const cid: i32 = next_id - 1 - @as(i32, @intCast(@rem(rng, win)));
            const cidu: usize = @intCast(cid);
            if (ob.o_act[cidu] == 1) {
                const px = ob.o_px[cidu];
                if (ob.o_side[cidu] == 0) {
                    ob.unlinkBook(&ob.b_head, &ob.b_tail, px, cid);
                    if (px == best_bid and ob.b_head[@intCast(px)] == -1) {
                        while (best_bid >= 0 and ob.b_head[@intCast(best_bid)] == -1) best_bid -= 1;
                    }
                } else {
                    ob.unlinkBook(&ob.a_head, &ob.a_tail, px, cid);
                    if (px == best_ask and ob.a_head[@intCast(px)] == -1) {
                        while (best_ask < @as(i32, @intCast(PMAX)) and ob.a_head[@intCast(best_ask)] == -1) best_ask += 1;
                    }
                }
                ob.o_act[cidu] = 0;
                cancels += 1;
            }
        } else {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const side: i32 = @intCast((rng >> 16) & 1);
            var mid: i32 = 1024;
            if (best_bid >= 0 and best_ask < @as(i32, @intCast(PMAX))) {
                mid = (best_bid + best_ask) >> 1;
            } else if (best_bid >= 0) {
                mid = best_bid;
            } else if (best_ask < @as(i32, @intCast(PMAX))) {
                mid = best_ask;
            }

            rng = (rng * 1103515245 + 12345) & 2147483647;
            var px: i32 = mid + @as(i32, @intCast(@rem(rng, 41))) - 20;
            if (px < 1) px = 1;
            if (px > @as(i32, @intCast(PMAX)) - 2) px = @as(i32, @intCast(PMAX)) - 2;
            rng = (rng * 1103515245 + 12345) & 2147483647;
            var qty: i64 = 1 + @rem(rng, 50);

            if (side == 0) {
                while (qty > 0 and best_ask <= px) {
                    const oid = ob.a_head[@intCast(best_ask)];
                    const oidu: usize = @intCast(oid);
                    const fill = if (qty < ob.o_qty[oidu]) qty else ob.o_qty[oidu];
                    qty -= fill;
                    ob.o_qty[oidu] -= fill;
                    trades += 1;
                    ck = @rem(ck * 31 + fill * 1009 + @as(i64, best_ask), MOD_V);
                    if (ob.o_qty[oidu] == 0) {
                        ob.unlinkBook(&ob.a_head, &ob.a_tail, best_ask, oid);
                        ob.o_act[oidu] = 0;
                        if (ob.a_head[@intCast(best_ask)] == -1) {
                            while (best_ask < @as(i32, @intCast(PMAX)) and ob.a_head[@intCast(best_ask)] == -1) best_ask += 1;
                        }
                    }
                }
                if (qty > 0) {
                    const oid = next_id;
                    next_id += 1;
                    const oidu: usize = @intCast(oid);
                    ob.o_side[oidu] = 0;
                    ob.o_px[oidu] = px;
                    ob.o_qty[oidu] = qty;
                    ob.o_act[oidu] = 1;
                    ob.pushBook(&ob.b_head, &ob.b_tail, px, oid);
                    if (px > best_bid) best_bid = px;
                }
            } else {
                while (qty > 0 and best_bid >= px) {
                    const oid = ob.b_head[@intCast(best_bid)];
                    const oidu: usize = @intCast(oid);
                    const fill = if (qty < ob.o_qty[oidu]) qty else ob.o_qty[oidu];
                    qty -= fill;
                    ob.o_qty[oidu] -= fill;
                    trades += 1;
                    ck = @rem(ck * 31 + fill * 1009 + @as(i64, best_bid), MOD_V);
                    if (ob.o_qty[oidu] == 0) {
                        ob.unlinkBook(&ob.b_head, &ob.b_tail, best_bid, oid);
                        ob.o_act[oidu] = 0;
                        if (ob.b_head[@intCast(best_bid)] == -1) {
                            while (best_bid >= 0 and ob.b_head[@intCast(best_bid)] == -1) best_bid -= 1;
                        }
                    }
                }
                if (qty > 0) {
                    const oid = next_id;
                    next_id += 1;
                    const oidu: usize = @intCast(oid);
                    ob.o_side[oidu] = 1;
                    ob.o_px[oidu] = px;
                    ob.o_qty[oidu] = qty;
                    ob.o_act[oidu] = 1;
                    ob.pushBook(&ob.a_head, &ob.a_tail, px, oid);
                    if (px < best_ask) best_ask = px;
                }
            }
        }
    }

    ck = @rem(ck * 37 + cancels * 17 + @as(i64, best_bid + 1) * 7 + @as(i64, best_ask), MOD_V);
    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ trades, ck });
    try writer.interface.flush();
}
