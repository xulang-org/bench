const std = @import("std");

const Map = struct {
    keys: [16]?[]const u8 = @splat(null),
    values: [16]i64 = @splat(0),

    fn slot(self: *const Map, key: []const u8) usize {
        var h: u64 = 14695981039346656037;
        for (key) |b| {
            h = (h ^ b) *% 1099511628211;
        }
        h &= 15;
        while (self.keys[@intCast(h)]) |existing| {
            if (std.mem.eql(u8, existing, key)) break;
            h = (h + 1) & 15;
        }
        return @intCast(h);
    }

    fn get(self: *const Map, key: []const u8) i64 {
        const i = self.slot(key);
        return if (self.keys[i] != null) self.values[i] else 0;
    }

    fn put(self: *Map, key: []const u8, value: i64) void {
        const i = self.slot(key);
        self.keys[i] = key;
        self.values[i] = value;
    }
};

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

pub fn main(init: std.process.Init) !void {
    var counts = Map{};
    var i: i64 = 0;
    while (i < 200000) : (i += 1) {
        const w = word(@rem(hashAt(1, i), 8));
        const count = counts.get(w);
        counts.put(w, count + 1);
    }

    var result: i64 = 0;
    i = 0;
    while (i < 8) : (i += 1) {
        result += (i + 1) * counts.get(word(i));
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n", .{result});
    try writer.interface.flush();
}
