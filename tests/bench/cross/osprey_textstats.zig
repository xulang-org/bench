// Osprey (MIT): benchmarks/cases/textstats; deterministic original workload.
// https://github.com/Nimblesite/osprey ; see tests/bench/osprey/README.md.

const std = @import("std");

fn hashAt(seed: i64, i: i64) i64 {
    return @rem(@rem((seed + i) * 16807, 2147483647) * 16807, 2147483647);
}

fn word(k: i64) []const u8 {
    if (k == 0) return "the";
    if (k == 1) return "quick";
    if (k == 2) return "brown";
    if (k == 3) return "fox";
    if (k == 4) return "jumps";
    if (k == 5) return "over";
    if (k == 6) return "lazy";
    return "dog";
}

fn score(w: []const u8) i64 {
    var result: i64 = @intCast(w.len);
    if (std.mem.indexOfScalar(u8, w, 'o') != null) result += 7;
    if (w.len > 0 and w[0] == 't') result += 3;
    return result;
}

pub fn main(init: std.process.Init) !void {
    var result: i64 = 0;
    var i: i64 = 0;
    while (i < 200000) : (i += 1) {
        result += score(word(@rem(hashAt(1, i), 8)));
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
