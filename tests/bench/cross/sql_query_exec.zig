const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const n_cust: usize = 8192;
    const ht_cap: usize = 16384;
    const ht_mask: i64 = 16383;
    const n_ord: usize = 200000;
    var rng: i64 = 42424242;

    const cust_id = try alloc.alloc(i64, n_cust);
    defer alloc.free(cust_id);
    const cust_reg = try alloc.alloc(i64, n_cust);
    defer alloc.free(cust_reg);
    const cust_tier = try alloc.alloc(i64, n_cust);
    defer alloc.free(cust_tier);
    const ht_key = try alloc.alloc(i64, ht_cap);
    defer alloc.free(ht_key);
    const ht_val = try alloc.alloc(i32, ht_cap);
    defer alloc.free(ht_val);
    @memset(ht_key, -1);
    @memset(ht_val, -1);

    for (0..n_cust) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const cid = 100000 + @as(i64, @intCast(i)) * 7 + @rem(rng, 5);
        cust_id[i] = cid;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cust_reg[i] = @rem(rng, 16);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        cust_tier[i] = @rem(rng, 4);
        var slot: usize = @intCast(((cid * 2654435761) >> 16) & ht_mask);
        while (ht_key[slot] != -1) {
            slot = (slot + 1) & @as(usize, @intCast(ht_mask));
        }
        ht_key[slot] = cid;
        ht_val[slot] = @intCast(i);
    }

    const ord_cid = try alloc.alloc(i64, n_ord);
    defer alloc.free(ord_cid);
    const ord_cat = try alloc.alloc(i64, n_ord);
    defer alloc.free(ord_cat);
    const ord_amt = try alloc.alloc(i64, n_ord);
    defer alloc.free(ord_amt);
    const ord_status = try alloc.alloc(i64, n_ord);
    defer alloc.free(ord_status);

    for (0..n_ord) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        if (@rem(rng, 20) < 17) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            ord_cid[i] = cust_id[@intCast(@rem(rng, @as(i64, @intCast(n_cust))))];
        } else {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            ord_cid[i] = 9000000 + @rem(rng, 50000);
        }
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ord_cat[i] = @rem(rng, 32);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ord_amt[i] = 100 + @rem(rng, 2000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        ord_status[i] = if (@rem(rng, 5) != 0) 1 else 0;
    }

    var grp_cnt: [512]i64 = undefined;
    var grp_rev: [512]i64 = undefined;
    var active: [512]i32 = undefined;
    var total_rows: i64 = 0;
    var ck: i64 = 0;

    for (0..16) |rnd| {
        const min_amt = 350 + @as(i64, @intCast(rnd)) * 50;
        @memset(&grp_cnt, 0);
        @memset(&grp_rev, 0);
        for (0..n_ord) |i| {
            if (ord_status[i] != 1) continue;
            const amt = ord_amt[i];
            if (amt < min_amt) continue;
            const cid = ord_cid[i];
            var slot: usize = @intCast(((cid * 2654435761) >> 16) & ht_mask);
            var found: i32 = -1;
            while (ht_key[slot] != -1) {
                if (ht_key[slot] == cid) {
                    found = ht_val[slot];
                    break;
                }
                slot = (slot + 1) & @as(usize, @intCast(ht_mask));
            }
            if (found == -1) continue;
            const ufound: usize = @intCast(found);
            const tier = cust_tier[ufound];
            if (tier == 0) continue;
            const gb: usize = @intCast(cust_reg[ufound] * 32 + ord_cat[i]);
            grp_cnt[gb] += 1;
            grp_rev[gb] += amt * tier;
            total_rows += 1;
        }

        var acnt: usize = 0;
        for (0..512) |b| {
            if (grp_cnt[b] > 0) {
                active[acnt] = @intCast(b);
                acnt += 1;
            }
        }
        for (1..acnt) |i| {
            const kb = active[i];
            const kr = grp_rev[@intCast(kb)];
            var j: isize = @as(isize, @intCast(i)) - 1;
            while (j >= 0) {
                const jb = active[@intCast(j)];
                const jr = grp_rev[@intCast(jb)];
                if (jr < kr or (jr == kr and jb > kb)) {
                    active[@intCast(j + 1)] = jb;
                    j -= 1;
                } else {
                    break;
                }
            }
            active[@intCast(j + 1)] = kb;
        }
        for (0..acnt) |i| {
            const gb = active[i];
            const ugb: usize = @intCast(gb);
            const row = @rem(@as(i64, gb) * 1_000_003 + grp_cnt[ugb] * 97 + @rem(grp_rev[ugb], MOD_V), MOD_V);
            ck = @rem(ck * 31 + row, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_rows, ck });
    try writer.interface.flush();
}
