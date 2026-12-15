const std = @import("std");

const MOD: i64 = 1_000_000_007;

const IntVec = struct {
    items: []i64,
    len: usize,

    fn init(alloc: std.mem.Allocator, cap: usize) !IntVec {
        const c = if (cap > 0) cap else 16;
        return .{
            .items = try alloc.alloc(i64, c),
            .len = 0,
        };
    }

    fn deinit(self: *IntVec, alloc: std.mem.Allocator) void {
        alloc.free(self.items);
    }

    fn push(self: *IntVec, alloc: std.mem.Allocator, x: i64) !void {
        if (self.len == self.items.len) {
            self.items = try alloc.realloc(self.items, self.items.len * 2);
        }
        self.items[self.len] = x;
        self.len += 1;
    }
};

fn pushStr(alloc: std.mem.Allocator, buf: *IntVec, s: []const u8) !void {
    for (s) |ch| {
        try buf.push(alloc, @intCast(ch));
    }
}

fn pushInt(alloc: std.mem.Allocator, buf: *IntVec, x_in: i64) !void {
    var x = x_in;
    if (x < 0) {
        try buf.push(alloc, 45);
        x = -x;
    }
    if (x == 0) {
        try buf.push(alloc, 48);
        return;
    }
    var digs: [32]i64 = undefined;
    var dc: usize = 0;
    while (x > 0) {
        digs[dc] = 48 + @rem(x, 10);
        dc += 1;
        x = @divTrunc(x, 10);
    }
    var i = dc;
    while (i > 0) {
        i -= 1;
        try buf.push(alloc, digs[i]);
    }
}

fn buildJsonPayload(alloc: std.mem.Allocator) !IntVec {
    var buf = try IntVec.init(alloc, 8192);
    errdefer buf.deinit(alloc);
    try pushStr(alloc, &buf, "{\"meta\":{\"id\":1000,\"active\":true,\"deleted\":false,\"note\":null,\"ratio\":-12.375e2},\"records\":[");
    var r: i64 = 0;
    while (r < 48) : (r += 1) {
        if (r > 0) {
            try buf.push(alloc, 44);
        }
        const v0 = @rem(r * 37 + 11, 997) - 400;
        const v1 = @rem(r * 53 + 7, 503);
        const v2 = -(r * 19 + 3);
        const v3 = r * 7 + 1;
        try pushStr(alloc, &buf, "{\"id\":");
        try pushInt(alloc, &buf, r);
        try pushStr(alloc, &buf, ",\"name\":\"item_");
        try pushInt(alloc, &buf, r);
        try buf.push(alloc, 92);
        try buf.push(alloc, 34);
        try buf.push(alloc, 118);
        try buf.push(alloc, 92);
        try buf.push(alloc, 92);
        try buf.push(alloc, 110);
        try buf.push(alloc, 34);
        if (@rem(r, 2) == 0) {
            try pushStr(alloc, &buf, ",\"ok\":true,\"err\":null,\"vals\":[");
        } else {
            try pushStr(alloc, &buf, ",\"ok\":false,\"err\":null,\"vals\":[");
        }
        try pushInt(alloc, &buf, v0);
        try buf.push(alloc, 44);
        try pushInt(alloc, &buf, v1);
        try buf.push(alloc, 46);
        try buf.push(alloc, 48 + @rem(r, 10));
        try buf.push(alloc, 44);
        try pushInt(alloc, &buf, v2);
        try pushStr(alloc, &buf, "e1,");
        try pushInt(alloc, &buf, v3);
        try pushStr(alloc, &buf, "],\"cfg\":{\"a\":");
        try pushInt(alloc, &buf, r * 3 + 1);
        try pushStr(alloc, &buf, ",\"b\":\"tag_");
        try buf.push(alloc, 48 + @rem(r, 7));
        try pushStr(alloc, &buf, "\",\"c\":[true,false,null]}}");
    }
    try pushStr(alloc, &buf, "]}");
    return buf;
}

const JsonParser = struct {
    alloc: std.mem.Allocator,
    buf: []const i64,
    pos: usize,
    kind: IntVec,
    val: IntVec,
    first_child: IntVec,
    next_sib: IntVec,

    fn init(alloc: std.mem.Allocator, buf: []const i64) !JsonParser {
        var kind = try IntVec.init(alloc, 1024);
        errdefer kind.deinit(alloc);
        var val = try IntVec.init(alloc, 1024);
        errdefer val.deinit(alloc);
        var first_child = try IntVec.init(alloc, 1024);
        errdefer first_child.deinit(alloc);
        const next_sib = try IntVec.init(alloc, 1024);
        return .{
            .alloc = alloc,
            .buf = buf,
            .pos = 0,
            .kind = kind,
            .val = val,
            .first_child = first_child,
            .next_sib = next_sib,
        };
    }

    fn deinit(self: *JsonParser) void {
        self.kind.deinit(self.alloc);
        self.val.deinit(self.alloc);
        self.first_child.deinit(self.alloc);
        self.next_sib.deinit(self.alloc);
    }

    fn newNode(self: *JsonParser, k: i64, v: i64) !i64 {
        const idx: i64 = @intCast(self.kind.len);
        try self.kind.push(self.alloc, k);
        try self.val.push(self.alloc, v);
        try self.first_child.push(self.alloc, -1);
        try self.next_sib.push(self.alloc, -1);
        return idx;
    }

    fn skipWs(self: *JsonParser) void {
        while (self.pos < self.buf.len) {
            const c = self.buf[self.pos];
            if (c == 32 or c == 9 or c == 10 or c == 13) {
                self.pos += 1;
            } else {
                break;
            }
        }
    }

    fn parseStringHash(self: *JsonParser) i64 {
        self.pos += 1;
        var h: i64 = 0;
        while (self.pos < self.buf.len) {
            const c = self.buf[self.pos];
            self.pos += 1;
            if (c == 34) {
                return h;
            }
            if (c == 92) {
                if (self.pos < self.buf.len) {
                    const ec = self.buf[self.pos];
                    self.pos += 1;
                    h = @rem(h * 131 + ec + 256, MOD);
                }
            } else {
                h = @rem(h * 131 + c, MOD);
            }
        }
        return h;
    }

    fn parseNumberHash(self: *JsonParser) i64 {
        var h: i64 = 0;
        if (self.pos < self.buf.len and self.buf[self.pos] == 45) {
            h = 45;
            self.pos += 1;
        }
        while (self.pos < self.buf.len and self.buf[self.pos] >= 48 and self.buf[self.pos] <= 57) {
            h = @rem(h * 131 + self.buf[self.pos], MOD);
            self.pos += 1;
        }
        if (self.pos < self.buf.len and self.buf[self.pos] == 46) {
            h = @rem(h * 131 + 46, MOD);
            self.pos += 1;
            while (self.pos < self.buf.len and self.buf[self.pos] >= 48 and self.buf[self.pos] <= 57) {
                h = @rem(h * 131 + self.buf[self.pos], MOD);
                self.pos += 1;
            }
        }
        if (self.pos < self.buf.len and (self.buf[self.pos] == 101 or self.buf[self.pos] == 69)) {
            h = @rem(h * 131 + 101, MOD);
            self.pos += 1;
            if (self.pos < self.buf.len and (self.buf[self.pos] == 43 or self.buf[self.pos] == 45)) {
                h = @rem(h * 131 + self.buf[self.pos], MOD);
                self.pos += 1;
            }
            while (self.pos < self.buf.len and self.buf[self.pos] >= 48 and self.buf[self.pos] <= 57) {
                h = @rem(h * 131 + self.buf[self.pos], MOD);
                self.pos += 1;
            }
        }
        return h;
    }

    fn parseVal(self: *JsonParser) !i64 {
        self.skipWs();
        const c = self.buf[self.pos];
        if (c == 123) {
            self.pos += 1;
            const node = try self.newNode(6, 0);
            const unode: usize = @intCast(node);
            self.skipWs();
            if (self.pos < self.buf.len and self.buf[self.pos] == 125) {
                self.pos += 1;
                return node;
            }
            var tail: i64 = -1;
            var cnt: i64 = 0;
            while (self.pos < self.buf.len) {
                self.skipWs();
                const kh = self.parseStringHash();
                self.skipWs();
                self.pos += 1;
                const child = try self.parseVal();
                self.val.items[unode] = @rem(self.val.items[unode] * 31 + kh, MOD);
                if (tail == -1) {
                    self.first_child.items[unode] = child;
                } else {
                    self.next_sib.items[@intCast(tail)] = child;
                }
                tail = child;
                cnt += 1;
                self.skipWs();
                if (self.pos < self.buf.len and self.buf[self.pos] == 44) {
                    self.pos += 1;
                } else {
                    self.pos += 1;
                    break;
                }
            }
            self.val.items[unode] = @rem(self.val.items[unode] * 31 + cnt, MOD);
            return node;
        } else if (c == 91) {
            self.pos += 1;
            const node = try self.newNode(5, 0);
            const unode: usize = @intCast(node);
            self.skipWs();
            if (self.pos < self.buf.len and self.buf[self.pos] == 93) {
                self.pos += 1;
                return node;
            }
            var tail: i64 = -1;
            var cnt: i64 = 0;
            while (self.pos < self.buf.len) {
                const child = try self.parseVal();
                if (tail == -1) {
                    self.first_child.items[unode] = child;
                } else {
                    self.next_sib.items[@intCast(tail)] = child;
                }
                tail = child;
                cnt += 1;
                self.skipWs();
                if (self.pos < self.buf.len and self.buf[self.pos] == 44) {
                    self.pos += 1;
                } else {
                    self.pos += 1;
                    break;
                }
            }
            self.val.items[unode] = cnt;
            return node;
        } else if (c == 34) {
            return try self.newNode(4, self.parseStringHash());
        } else if (c == 116) {
            self.pos += 4;
            return try self.newNode(2, 1);
        } else if (c == 102) {
            self.pos += 5;
            return try self.newNode(2, 0);
        } else if (c == 110) {
            self.pos += 4;
            return try self.newNode(1, 0);
        } else {
            return try self.newNode(3, self.parseNumberHash());
        }
    }

    fn walk(self: *const JsonParser, u: i64) i64 {
        const uu: usize = @intCast(u);
        var h = @rem(self.kind.items[uu] * 1_000_003 + self.val.items[uu], MOD);
        var ch = self.first_child.items[uu];
        while (ch != -1) {
            h = @rem(h * 31 + self.walk(ch), MOD);
            ch = self.next_sib.items[@intCast(ch)];
        }
        return h;
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var buf = try buildJsonPayload(alloc);
    defer buf.deinit(alloc);

    var tot_nodes: i64 = 0;
    var tot_hash: i64 = 0;
    var r: i64 = 0;
    while (r < 400) : (r += 1) {
        const v = 1000 + r;
        buf.items[14] = 48 + @rem(@divTrunc(v, 1000), 10);
        buf.items[15] = 48 + @rem(@divTrunc(v, 100), 10);
        buf.items[16] = 48 + @rem(@divTrunc(v, 10), 10);
        buf.items[17] = 48 + @rem(v, 10);

        var p = try JsonParser.init(alloc, buf.items[0..buf.len]);
        defer p.deinit();
        const root = try p.parseVal();
        tot_nodes += @intCast(p.kind.len);
        tot_hash = @rem(tot_hash + p.walk(root), MOD);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ tot_nodes, tot_hash });
    try writer.interface.flush();
}
