const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

const Vec64 = struct {
    data: []i64,
    len: usize,
    alloc: std.mem.Allocator,

    fn init(alloc: std.mem.Allocator, cap: usize) !Vec64 {
        return .{
            .data = try alloc.alloc(i64, cap),
            .len = 0,
            .alloc = alloc,
        };
    }

    fn deinit(self: *Vec64) void {
        self.alloc.free(self.data);
    }

    fn push(self: *Vec64, x: i64) !void {
        if (self.len == self.data.len) {
            const new_cap = self.data.len * 2;
            const new_data = try self.alloc.alloc(i64, new_cap);
            @memcpy(new_data[0..self.len], self.data[0..self.len]);
            self.alloc.free(self.data);
            self.data = new_data;
        }
        self.data[self.len] = x;
        self.len += 1;
    }

    fn pushStr(self: *Vec64, s: []const u8) !void {
        for (s) |b| {
            try self.push(@intCast(b));
        }
    }

    fn pushInt(self: *Vec64, x_in: i64) !void {
        var x = x_in;
        if (x < 0) {
            try self.push(45);
            x = -x;
        }
        if (x == 0) {
            try self.push(48);
            return;
        }
        var digs: [16]i64 = undefined;
        var dc: usize = 0;
        while (x > 0) {
            digs[dc] = 48 + @rem(x, 10);
            dc += 1;
            x = @divTrunc(x, 10);
        }
        var i: usize = dc;
        while (i > 0) {
            i -= 1;
            try self.push(digs[i]);
        }
    }

    fn push2d(self: *Vec64, x: i64) !void {
        try self.push(48 + @divTrunc(x, 10));
        try self.push(48 + @rem(x, 10));
    }
};

const ValRes = struct {
    val: i64,
    nextp: usize,
};

fn parseVal(doc: []const i64, p_in: usize, n: usize) ValRes {
    var p = p_in;
    if (doc[p] == 34) {
        p += 1;
        var vh: i64 = 17;
        while (p < n and doc[p] != 34) {
            var ch = doc[p];
            if (ch == 92 and p + 1 < n) {
                p += 1;
                const e = doc[p];
                if (e == 110) {
                    ch = 10;
                } else if (e == 116) {
                    ch = 9;
                } else if (e == 34) {
                    ch = 34;
                } else if (e == 92) {
                    ch = 92;
                } else {
                    ch = e;
                }
            }
            vh = @rem(vh * 131 + ch, MOD_V);
            p += 1;
        }
        if (p < n) p += 1;
        return .{ .val = vh, .nextp = p };
    } else if (doc[p] == 91) {
        p += 1;
        var ah: i64 = 29;
        while (p < n) {
            while (p < n and (doc[p] == 32 or doc[p] == 9 or doc[p] == 44)) p += 1;
            if (p >= n or doc[p] == 93) {
                if (p < n) p += 1;
                break;
            }
            const sub = parseVal(doc, p, n);
            ah = @rem(ah * 257 + sub.val, MOD_V);
            p = sub.nextp;
        }
        return .{ .val = ah, .nextp = p };
    } else if (doc[p] == 116) {
        return .{ .val = 1, .nextp = p + 4 };
    } else if (doc[p] == 102) {
        return .{ .val = 0, .nextp = p + 5 };
    }
    var neg = false;
    if (doc[p] == 45) {
        neg = true;
        p += 1;
    }
    var v: i64 = 0;
    while (p < n and ((doc[p] >= 48 and doc[p] <= 57) or doc[p] == 95)) {
        if (doc[p] != 95) v = v * 10 + (doc[p] - 48);
        p += 1;
    }
    if (neg) v = -v;
    v = @mod(v, MOD_V);
    return .{ .val = v, .nextp = p };
}

pub fn main(init: std.process.Init) !void {
    var dv = try Vec64.init(init.gpa, 16384);
    defer dv.deinit();

    try dv.pushStr("# Auto-generated microservice configuration\n");
    var s: i64 = 0;
    while (s < 48) : (s += 1) {
        try dv.pushStr("\n[svc_");
        try dv.push2d(s);
        try dv.pushStr("]\n");
        try dv.pushStr("name = \"worker-");
        try dv.push2d(s);
        try dv.pushStr("\\tprod\\n\\\"v");
        try dv.pushInt(@rem(s, 5));
        try dv.pushStr("\\\"\" # inline comment\n");
        try dv.pushStr("port = ");
        try dv.pushInt(8000 + s * 10);
        try dv.push(10);
        try dv.pushStr("max_conn = ");
        try dv.pushInt(1000 + @rem(s, 7) * 500);
        try dv.push(95);
        try dv.pushInt(100 + s);
        try dv.push(10);
        if ((s & 1) == 0) {
            try dv.pushStr("enabled = true\n");
        } else {
            try dv.pushStr("enabled = false\n");
        }
        if (@rem(s, 9) == 0) {
            try dv.pushStr("timeout_ms = -");
            try dv.pushInt(50 + s * 3);
            try dv.push(10);
        } else {
            try dv.pushStr("timeout_ms = ");
            try dv.pushInt(250 + s * 15);
            try dv.push(10);
        }
        try dv.pushStr("retries = [");
        try dv.pushInt(1 + @rem(s, 3));
        try dv.pushStr(", ");
        try dv.pushInt(2 + @rem(s, 5));
        try dv.pushStr(", ");
        try dv.pushInt(4 + @rem(s, 7));
        try dv.pushStr(", ");
        try dv.pushInt(8 + @rem(s, 11));
        try dv.pushStr("]\n");
        try dv.pushStr("endpoints = [\"/v1/s");
        try dv.pushInt(s);
        try dv.pushStr("\", \"/health\\t");
        try dv.pushInt(s);
        try dv.pushStr("\", \"/metrics\"]\n");
    }

    const doc = dv.data[0..dv.len];
    const n = doc.len;
    var total_entries: i64 = 0;
    var ck: i64 = 0;
    var rnd: i64 = 0;
    while (rnd < 1000) : (rnd += 1) {
        var pos: usize = 0;
        var sec_hash: i64 = 0;
        var entries: i64 = 0;
        var round_ck: i64 = 0;
        while (pos < n) {
            while (pos < n and (doc[pos] == 32 or doc[pos] == 9 or doc[pos] == 10 or doc[pos] == 13)) pos += 1;
            if (pos >= n) break;
            const c = doc[pos];
            if (c == 35) {
                while (pos < n and doc[pos] != 10) pos += 1;
                continue;
            }
            if (c == 91) {
                pos += 1;
                var sh: i64 = 0;
                while (pos < n and doc[pos] != 93) {
                    sh = @rem(sh * 131 + doc[pos], MOD_V);
                    pos += 1;
                }
                if (pos < n) pos += 1;
                sec_hash = sh;
                while (pos < n and doc[pos] != 10) pos += 1;
                continue;
            }
            var kh = sec_hash;
            while (pos < n and doc[pos] != 61 and doc[pos] != 32 and doc[pos] != 9 and doc[pos] != 10) {
                kh = @rem(kh * 131 + doc[pos], MOD_V);
                pos += 1;
            }
            while (pos < n and (doc[pos] == 32 or doc[pos] == 9)) pos += 1;
            if (pos < n and doc[pos] == 61) pos += 1;
            while (pos < n and (doc[pos] == 32 or doc[pos] == 9)) pos += 1;
            const res = parseVal(doc, pos, n);
            pos = res.nextp;
            while (pos < n and doc[pos] != 10) pos += 1;
            entries += 1;
            round_ck = @rem(round_ck * 31 + @rem(kh * 7 + res.val + rnd, MOD_V), MOD_V);
        }
        total_entries += entries;
        ck = @rem(ck * 37 + round_ck, MOD_V);
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_entries, ck });
    try writer.interface.flush();
}
