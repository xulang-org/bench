const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;
    const n_prefixes: usize = 16384;
    const n_lookups: usize = 400000;
    const max_nodes: usize = 262144;

    const ch0 = try alloc.alloc(i32, max_nodes);
    defer alloc.free(ch0);
    const ch1 = try alloc.alloc(i32, max_nodes);
    defer alloc.free(ch1);
    const nhop = try alloc.alloc(i32, max_nodes);
    defer alloc.free(nhop);

    @memset(ch0, -1);
    @memset(ch1, -1);
    @memset(nhop, -1);

    var n_nodes: i32 = 1;
    var rng: i64 = 77553311;

    for (0..n_prefixes) |pi| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const lo = rng & 65535;
        const ip = (hi << 16) | lo;
        const plen: i32 = 8 + @as(i32, @intCast(@rem(rng >> 16, 25)));
        const hop: i32 = 1 + @as(i32, @intCast(pi & 1023));
        var cur: i32 = 0;
        const limit: i32 = 32 - plen;
        var b: i32 = 31;
        while (b >= limit) : (b -= 1) {
            const cur_idx: usize = @intCast(cur);
            const bit = (ip >> @as(u6, @intCast(b))) & 1;
            if (bit == 0) {
                if (ch0[cur_idx] == -1) {
                    ch0[cur_idx] = n_nodes;
                    n_nodes += 1;
                }
                cur = ch0[cur_idx];
            } else {
                if (ch1[cur_idx] == -1) {
                    ch1[cur_idx] = n_nodes;
                    n_nodes += 1;
                }
                cur = ch1[cur_idx];
            }
        }
        nhop[@intCast(cur)] = hop;
    }

    var matched: i64 = 0;
    var ck: i64 = 0;
    for (0..n_lookups) |li| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const lo = rng & 65535;
        const ip = (hi << 16) | lo;
        if ((li % 100) == 0) {
            const plen: i32 = 12 + @as(i32, @intCast(@rem(rng >> 16, 17)));
            const hop: i32 = 1025 + @as(i32, @intCast((li / 100) & 511));
            var cur: i32 = 0;
            const limit: i32 = 32 - plen;
            var b: i32 = 31;
            while (b >= limit) : (b -= 1) {
                const cur_idx: usize = @intCast(cur);
                const bit = (ip >> @as(u6, @intCast(b))) & 1;
                if (bit == 0) {
                    if (ch0[cur_idx] == -1) {
                        ch0[cur_idx] = n_nodes;
                        n_nodes += 1;
                    }
                    cur = ch0[cur_idx];
                } else {
                    if (ch1[cur_idx] == -1) {
                        ch1[cur_idx] = n_nodes;
                        n_nodes += 1;
                    }
                    cur = ch1[cur_idx];
                }
            }
            nhop[@intCast(cur)] = hop;
        }
        var cur: i32 = 0;
        var best_hop: i32 = -1;
        var b: i32 = 31;
        while (b >= 0 and cur != -1) : (b -= 1) {
            const cur_idx: usize = @intCast(cur);
            if (nhop[cur_idx] != -1) best_hop = nhop[cur_idx];
            cur = if (((ip >> @as(u6, @intCast(b))) & 1) == 0) ch0[cur_idx] else ch1[cur_idx];
        }
        if (cur != -1 and nhop[@intCast(cur)] != -1) best_hop = nhop[@intCast(cur)];
        if (best_hop != -1) {
            matched += 1;
            ck = @rem(ck * 31 + best_hop, mod_v);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ matched, ck });
    try writer.interface.flush();
}
