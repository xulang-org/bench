const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const seed = "alpha,beta,gamma,delta;omega,phi,chi;lambda,mu,nu";
    const seed_len = seed.len;
    const base_len = seed_len * 384;

    const base = try init.gpa.alloc(u8, base_len);
    defer init.gpa.free(base);
    for (0..384) |i| {
        @memcpy(base[i * seed_len .. (i + 1) * seed_len], seed);
    }

    var total: i64 = 0;
    const s = try init.gpa.alloc(u8, base_len);
    defer init.gpa.free(s);
    const line = try init.gpa.alloc(u8, base_len + 256);
    defer init.gpa.free(line);
    var part_starts: [2048]usize = undefined;
    var part_ends: [2048]usize = undefined;

    for (0..2500) |_| {
        for (0..base_len) |k| {
            s[k] = if (base[k] == 'a') 'A' else base[k];
        }
        total += @intCast(base_len);

        var part_count: usize = 0;
        var cur: usize = 0;
        while (cur < base_len) {
            var next = cur;
            while (next < base_len and s[next] != ';') next += 1;
            part_starts[part_count] = cur;
            part_ends[part_count] = next;
            part_count += 1;
            if (next >= base_len) break;
            cur = next + 1;
        }
        total += @intCast(part_count);

        var line_len: usize = 0;
        for (0..part_count) |j| {
            const ps = part_starts[j];
            const pe = part_ends[j];
            const plen = pe - ps;
            total += @intCast(plen);
            if (plen > 0 and s[ps] == 'A') {
                total += 1;
            }
            for (s[ps..pe]) |ch| {
                if (ch == 'a') total += 1;
            }
            if (j > 0) {
                line[line_len] = '|';
                line_len += 1;
            }
            @memcpy(line[line_len .. line_len + plen], s[ps..pe]);
            line_len += plen;
        }
        total += @intCast(line_len);

        var start: usize = 0;
        while (start < line_len and std.ascii.isWhitespace(line[start])) start += 1;
        var end: usize = line_len;
        while (end > start and std.ascii.isWhitespace(line[end - 1])) end -= 1;
        const trimmed_len = end - start;

        const read_n = @min(trimmed_len, 256);
        total += @intCast(read_n);
        const rem = trimmed_len - read_n;
        if (rem > 0) total += @intCast(rem);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{total});
    try writer.interface.flush();
}
