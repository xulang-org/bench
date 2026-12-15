const std = @import("std");

const MOD_V: i64 = 1000000007;

fn mix32(x: i64) i64 {
    const mask: i64 = 4294967295;
    const mul: i64 = 73244475;
    var h = x & mask;
    h = h ^ (h >> 16);
    h = (h * mul) & mask;
    h = h ^ (h >> 16);
    h = (h * mul) & mask;
    h = h ^ (h >> 16);
    return h;
}

fn siftMaxRing(rt: []i64, rn: []i64, start: usize, n: usize) void {
    var i = start;
    while (true) {
        const l = i * 2 + 1;
        if (l >= n) break;
        var best = l;
        const r = l + 1;
        if (r < n and rt[r] > rt[best]) {
            best = r;
        }
        if (rt[i] < rt[best]) {
            const tt = rt[i];
            rt[i] = rt[best];
            rt[best] = tt;
            const tn = rn[i];
            rn[i] = rn[best];
            rn[best] = tn;
            i = best;
        } else {
            break;
        }
    }
}

fn heapsortRing(rt: []i64, rn: []i64, n: usize) void {
    var start = n / 2;
    while (start > 0) {
        start -= 1;
        siftMaxRing(rt, rn, start, n);
    }
    var end = n - 1;
    while (end > 0) : (end -= 1) {
        const tt = rt[0];
        rt[0] = rt[end];
        rt[end] = tt;
        const tn = rn[0];
        rn[0] = rn[end];
        rn[end] = tn;
        siftMaxRing(rt, rn, 0, end);
    }
}

fn buildRing(alive: *const [48]i64, ring_tok: []i64, ring_node: []i64) usize {
    const max_nodes: usize = 48;
    const vnodes: usize = 128;
    const gold_c: i64 = 2654435769;
    var sz: usize = 0;
    for (0..max_nodes) |nid| {
        if (alive[nid] == 1) {
            for (0..vnodes) |v| {
                ring_tok[sz] = mix32(((@as(i64, @intCast(nid)) << 10) | @as(i64, @intCast(v))) ^ gold_c);
                ring_node[sz] = @intCast(nid);
                sz += 1;
            }
        }
    }
    heapsortRing(ring_tok, ring_node, sz);
    return sz;
}

fn routeTok(ring_tok: []const i64, ring_node: []const i64, tok: i64, sz: usize) i64 {
    var lo: usize = 0;
    var hi: usize = sz;
    while (lo < hi) {
        const mid = (lo + hi) >> 1;
        if (ring_tok[mid] < tok) {
            lo = mid + 1;
        } else {
            hi = mid;
        }
    }
    if (lo == sz) {
        lo = 0;
    }
    return ring_node[lo];
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mask32: i64 = 4294967295;
    const max_nodes: usize = 48;
    const vnodes: usize = 128;
    const n_keys: usize = 150000;

    var alive: [48]i64 = undefined;
    var node_load: [48]i64 = undefined;
    for (0..max_nodes) |nid| {
        alive[nid] = if (nid < 32) 1 else 0;
        node_load[nid] = 0;
    }

    const ring_tok = try alloc.alloc(i64, max_nodes * vnodes);
    defer alloc.free(ring_tok);
    const ring_node = try alloc.alloc(i64, max_nodes * vnodes);
    defer alloc.free(ring_node);
    const key_tok = try alloc.alloc(i64, n_keys);
    defer alloc.free(key_tok);
    const prev_owner = try alloc.alloc(i64, n_keys);
    defer alloc.free(prev_owner);

    for (0..n_keys) |i| {
        key_tok[i] = mix32((@as(i64, @intCast(i)) * 2654435761 + 12345) & mask32);
    }

    var ring_sz = buildRing(&alive, ring_tok, ring_node);
    var ck: i64 = 0;
    for (0..4) |p| {
        const salt = @as(i64, @intCast(p)) * 7919;
        for (0..n_keys) |i| {
            const t = mix32((key_tok[i] + salt) & mask32);
            const owner = routeTok(ring_tok, ring_node, t, ring_sz);
            node_load[@intCast(owner)] += 1;
            ck = @rem(ck * 31 + owner + 1, MOD_V);
        }
    }

    for (0..n_keys) |i| {
        prev_owner[i] = routeTok(ring_tok, ring_node, key_tok[i], ring_sz);
    }

    var total_moved: i64 = 0;
    for (0..4) |step| {
        if (step == 0) {
            alive[32] = 1;
            alive[33] = 1;
            alive[34] = 1;
            alive[35] = 1;
        } else if (step == 1) {
            alive[5] = 0;
            alive[19] = 0;
        } else if (step == 2) {
            alive[36] = 1;
            alive[37] = 1;
            alive[38] = 1;
            alive[39] = 1;
            alive[40] = 1;
            alive[41] = 1;
        } else {
            alive[2] = 0;
            alive[11] = 0;
            alive[24] = 0;
            alive[33] = 0;
        }
        ring_sz = buildRing(&alive, ring_tok, ring_node);
        var moved: i64 = 0;
        for (0..n_keys) |i| {
            const o = routeTok(ring_tok, ring_node, key_tok[i], ring_sz);
            if (o != prev_owner[i]) {
                moved += 1;
                prev_owner[i] = o;
            }
            ck = @rem(ck * 31 + o + 1, MOD_V);
        }
        total_moved += moved;
        ck = @rem(ck * 37 + moved, MOD_V);
    }

    for (0..max_nodes) |nid| {
        ck = @rem(ck * 31 + node_load[nid], MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_moved, ck });
    try writer.interface.flush();
}
