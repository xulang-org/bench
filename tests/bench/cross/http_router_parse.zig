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
        var digs: [24]i64 = undefined;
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
};

fn hexVal(b: i64) i64 {
    if (b >= 48 and b <= 57) return b - 48;
    if (b >= 65 and b <= 70) return b - 55;
    if (b >= 97 and b <= 102) return b - 87;
    return -1;
}

fn decodePctHash(buf: []const i64, start: usize, end: usize) i64 {
    var h: i64 = 0;
    var i: usize = start;
    while (i < end) {
        const b = buf[i];
        var ch = b;
        if (b == 43) {
            ch = 32;
            i += 1;
        } else if (b == 37 and i + 2 < end) {
            const hi = hexVal(buf[i + 1]);
            const lo = hexVal(buf[i + 2]);
            if (hi >= 0 and lo >= 0) {
                ch = (hi << 4) | lo;
                i += 3;
            } else {
                i += 1;
            }
        } else {
            i += 1;
        }
        h = @rem(h * 131 + ch, MOD_V);
    }
    return h;
}

const TrieRouter = struct {
    node_edge_head: [64]i32 = undefined,
    node_param: [64]i32 = undefined,
    node_wild: [64]i32 = undefined,
    node_routes: [64 * 5]i32 = undefined,
    node_cnt: usize = 0,
    edge_off: [64]usize = undefined,
    edge_len: [64]usize = undefined,
    edge_child: [64]i32 = undefined,
    edge_next: [64]i32 = undefined,
    edge_cnt: usize = 0,
    seg_pool: [512]i64 = undefined,
    pool_len: usize = 0,

    fn newNode(self: *TrieRouter) i32 {
        const idx = self.node_cnt;
        self.node_cnt += 1;
        self.node_edge_head[idx] = -1;
        self.node_param[idx] = -1;
        self.node_wild[idx] = -1;
        for (0..5) |m| {
            self.node_routes[idx * 5 + m] = 0;
        }
        return @intCast(idx);
    }

    fn eqSliceStr(pool: []const i64, off: usize, ln: usize, s: []const u8) bool {
        if (ln != s.len) return false;
        for (0..ln) |i| {
            if (pool[off + i] != @as(i64, s[i])) return false;
        }
        return true;
    }

    fn eqBufPool(buf: []const i64, s: usize, ln: usize, pool: []const i64, off: usize, plen: usize) bool {
        if (ln != plen) return false;
        for (0..ln) |i| {
            if (buf[s + i] != pool[off + i]) return false;
        }
        return true;
    }

    fn addRoute(self: *TrieRouter, method: usize, pat: []const []const u8, rid: i32) void {
        var cur: usize = 0;
        for (pat) |seg| {
            if (std.mem.eql(u8, seg, "*")) {
                if (self.node_wild[cur] < 0) self.node_wild[cur] = self.newNode();
                cur = @intCast(self.node_wild[cur]);
            } else if (seg[0] == ':') {
                if (self.node_param[cur] < 0) self.node_param[cur] = self.newNode();
                cur = @intCast(self.node_param[cur]);
            } else {
                var e = self.node_edge_head[cur];
                var found: i32 = -1;
                while (e >= 0) {
                    const eu: usize = @intCast(e);
                    if (eqSliceStr(&self.seg_pool, self.edge_off[eu], self.edge_len[eu], seg)) {
                        found = e;
                        break;
                    }
                    e = self.edge_next[eu];
                }
                if (found >= 0) {
                    cur = @intCast(self.edge_child[@intCast(found)]);
                } else {
                    const nxt = self.newNode();
                    const off = self.pool_len;
                    for (seg) |ch| {
                        self.seg_pool[self.pool_len] = @intCast(ch);
                        self.pool_len += 1;
                    }
                    const ei = self.edge_cnt;
                    self.edge_cnt += 1;
                    self.edge_off[ei] = off;
                    self.edge_len[ei] = seg.len;
                    self.edge_child[ei] = nxt;
                    self.edge_next[ei] = self.node_edge_head[cur];
                    self.node_edge_head[cur] = @intCast(ei);
                    cur = @intCast(nxt);
                }
            }
        }
        self.node_routes[cur * 5 + method] = rid;
    }
};

fn matchLowerKey(buf: []const i64, s: usize, e: usize, target: []const u8) bool {
    if (e - s != target.len) return false;
    for (0..target.len) |i| {
        var c = buf[s + i];
        if (c >= 65 and c <= 90) c += 32;
        if (c != @as(i64, target[i])) return false;
    }
    return true;
}

pub fn main(init: std.process.Init) !void {
    var rt = TrieRouter{};
    _ = rt.newNode();

    const p1 = [_][]const u8{"health"};
    const p2 = [_][]const u8{"metrics"};
    const p3 = [_][]const u8{ "api", "v1", "users", ":id" };
    const p4 = [_][]const u8{ "api", "v1", "users" };
    const p5 = [_][]const u8{ "api", "v1", "users", ":id", "posts", ":pid" };
    const p6 = [_][]const u8{ "api", "v1", "users", ":id", "posts", ":pid" };
    const p7 = [_][]const u8{ "api", "v1", "orders", ":oid", "items" };
    const p8 = [_][]const u8{ "api", "v1", "orders", ":oid", "status" };
    const p9 = [_][]const u8{ "api", "v1", "orgs", ":org", "repos", ":repo", "issues", ":num" };
    const p10 = [_][]const u8{ "api", "v1", "orgs", ":org", "repos", ":repo", "issues" };
    const p11 = [_][]const u8{ "api", "v2", "search" };
    const p12 = [_][]const u8{ "static", "*" };
    rt.addRoute(1, &p1, 1);
    rt.addRoute(1, &p2, 2);
    rt.addRoute(1, &p3, 3);
    rt.addRoute(2, &p4, 4);
    rt.addRoute(1, &p5, 5);
    rt.addRoute(4, &p6, 6);
    rt.addRoute(1, &p7, 7);
    rt.addRoute(3, &p8, 8);
    rt.addRoute(1, &p9, 9);
    rt.addRoute(2, &p10, 10);
    rt.addRoute(1, &p11, 11);
    rt.addRoute(1, &p12, 12);

    const users = [_][]const u8{ "alice", "bob42", "charlie", "dana_9", "eve", "frank01", "grace", "heidi" };
    const orgs = [_][]const u8{ "xulang", "acme", "nebula", "kernel" };
    const repos = [_][]const u8{ "xu", "bench", "runtime", "stdlib", "docs" };
    const queries = [_][]const u8{
        "page=2&limit=50&q=hello+world%21",
        "sort=desc&filter=open%2Factive&tag=v1%2E0",
        "q=%41%42%43+test%20case&offset=100",
        "",
        "lang=zh%2DCN&mode=fast&debug=1",
        "path=%2Fusr%2Fbin&retry=3",
    };

    var req_buf = try Vec64.init(init.gpa, 65536);
    defer req_buf.deinit();
    var req_off: [240]usize = undefined;
    var req_len: [240]usize = undefined;
    var rng: i64 = 246813579;

    for (0..240) |i| {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const k = @rem(rng, 14);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const u = users[@intCast(@rem(rng, 8))];
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const pid = 100 + @rem(rng, 900);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const oid = 10000 + @rem(rng, 90000);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const org = orgs[@intCast(@rem(rng, 4))];
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const repo = repos[@intCast(@rem(rng, 5))];
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const num = 1 + @rem(rng, 500);
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const q = queries[@intCast(@rem(rng, 6))];
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const cl = @rem(rng, 4096);

        const off = req_buf.len;
        req_off[i] = off;
        if (k == 0) {
            try req_buf.pushStr("GET /health");
        } else if (k == 1) {
            try req_buf.pushStr("GET /metrics");
        } else if (k == 2) {
            try req_buf.pushStr("GET /api/v1/users/");
            try req_buf.pushStr(u);
        } else if (k == 3) {
            try req_buf.pushStr("POST /api/v1/users");
        } else if (k == 4) {
            try req_buf.pushStr("GET /api/v1/users/");
            try req_buf.pushStr(u);
            try req_buf.pushStr("/posts/");
            try req_buf.pushInt(pid);
        } else if (k == 5) {
            try req_buf.pushStr("DELETE /api/v1/users/");
            try req_buf.pushStr(u);
            try req_buf.pushStr("/posts/");
            try req_buf.pushInt(pid);
        } else if (k == 6) {
            try req_buf.pushStr("GET /api/v1/orders/");
            try req_buf.pushInt(oid);
            try req_buf.pushStr("/items");
        } else if (k == 7) {
            try req_buf.pushStr("PUT /api/v1/orders/");
            try req_buf.pushInt(oid);
            try req_buf.pushStr("/status");
        } else if (k == 8) {
            try req_buf.pushStr("GET /api/v1/orgs/");
            try req_buf.pushStr(org);
            try req_buf.pushStr("/repos/");
            try req_buf.pushStr(repo);
            try req_buf.pushStr("/issues/");
            try req_buf.pushInt(num);
        } else if (k == 9) {
            try req_buf.pushStr("POST /api/v1/orgs/");
            try req_buf.pushStr(org);
            try req_buf.pushStr("/repos/");
            try req_buf.pushStr(repo);
            try req_buf.pushStr("/issues");
        } else if (k == 10) {
            try req_buf.pushStr("GET /api/v2/search");
        } else if (k == 11) {
            try req_buf.pushStr("GET /static/js/");
            try req_buf.pushStr(repo);
            try req_buf.pushStr("/bundle_");
            try req_buf.pushInt(pid);
            try req_buf.pushStr(".js");
        } else if (k == 12) {
            try req_buf.pushStr("GET /api/v1/unknown/");
            try req_buf.pushStr(u);
            try req_buf.pushStr("/nope");
        } else {
            try req_buf.pushStr("POST /health");
        }

        if (q.len > 0) {
            try req_buf.push(63);
            try req_buf.pushStr(q);
        }
        try req_buf.pushStr(" HTTP/1.1\r\n");
        if ((i % 3) != 0) {
            try req_buf.pushStr("Host: api.xulang.org\r\n");
        } else {
            try req_buf.pushStr("HOST: api.xulang.org\r\n");
        }
        try req_buf.pushStr("User-Agent: xu-bench/1.0\r\n");
        if ((i & 1) == 0) {
            try req_buf.pushStr("Content-Length: ");
        } else {
            try req_buf.pushStr("content-length: ");
        }
        try req_buf.pushInt(cl);
        try req_buf.pushStr("\r\nX-Request-Id: req-");
        try req_buf.pushInt(@intCast(i));
        try req_buf.push(45);
        try req_buf.pushInt(num);
        try req_buf.pushStr("\r\n\r\n");
        req_len[i] = req_buf.len - off;
    }

    const buf = req_buf.data[0..req_buf.len];
    var seg_starts: [16]usize = undefined;
    var seg_ends: [16]usize = undefined;
    var matched: i64 = 0;
    var ck: i64 = 0;

    for (0..500) |_| {
        for (0..240) |ri| {
            const r_start = req_off[ri];
            const r_end = r_start + req_len[ri];
            var sp1 = r_start;
            while (buf[sp1] != 32) sp1 += 1;
            const mlen = sp1 - r_start;
            var mc: i64 = 0;
            if (mlen == 3 and buf[r_start] == 71) {
                mc = 1;
            } else if (mlen == 4 and buf[r_start] == 80) {
                mc = 2;
            } else if (mlen == 3 and buf[r_start] == 80) {
                mc = 3;
            } else if (mlen == 6 and buf[r_start] == 68) {
                mc = 4;
            }

            const t_start = sp1 + 1;
            var sp2 = t_start;
            while (buf[sp2] != 32) sp2 += 1;
            var crlf = sp2 + 1;
            while (!(buf[crlf] == 13 and buf[crlf + 1] == 10)) crlf += 1;
            var qpos: ?usize = null;
            for (t_start..sp2) |p| {
                if (buf[p] == 63) {
                    qpos = p;
                    break;
                }
            }
            const path_end = qpos orelse sp2;
            var n_segs: usize = 0;
            var sp = t_start;
            while (sp < path_end) {
                while (sp < path_end and buf[sp] == 47) sp += 1;
                if (sp >= path_end) break;
                var se = sp;
                while (se < path_end and buf[se] != 47) se += 1;
                seg_starts[n_segs] = sp;
                seg_ends[n_segs] = se;
                n_segs += 1;
                sp = se;
            }

            var pos = crlf + 2;
            var hdr_cnt: i64 = 0;
            var content_len: i64 = 0;
            var req_id_hash: i64 = 0;
            while (pos < r_end) {
                var lend = pos;
                while (lend + 1 < r_end and !(buf[lend] == 13 and buf[lend + 1] == 10)) lend += 1;
                if (lend == pos) break;
                var col = pos;
                while (col < lend and buf[col] != 58) col += 1;
                var vs = col + 1;
                while (vs < lend and (buf[vs] == 32 or buf[vs] == 9)) vs += 1;
                var ve = lend;
                while (ve > vs and (buf[ve - 1] == 32 or buf[ve - 1] == 9)) ve -= 1;
                hdr_cnt += 1;
                if (matchLowerKey(buf, pos, col, "content-length")) {
                    var v: i64 = 0;
                    for (vs..ve) |vp| v = v * 10 + (buf[vp] - 48);
                    content_len = v;
                } else if (matchLowerKey(buf, pos, col, "x-request-id")) {
                    for (vs..ve) |vp| req_id_hash = @rem(req_id_hash * 31 + buf[vp], MOD_V);
                }
                pos = lend + 2;
            }

            var cur: usize = 0;
            var sj: usize = 0;
            var dead = false;
            var ph: i64 = 0;
            while (sj < n_segs) {
                const ss = seg_starts[sj];
                const sln = seg_ends[sj] - ss;
                var e = rt.node_edge_head[cur];
                var nxt: i32 = -1;
                while (e >= 0) {
                    const eu: usize = @intCast(e);
                    if (TrieRouter.eqBufPool(buf, ss, sln, &rt.seg_pool, rt.edge_off[eu], rt.edge_len[eu])) {
                        nxt = rt.edge_child[eu];
                        break;
                    }
                    e = rt.edge_next[eu];
                }
                if (nxt >= 0) {
                    cur = @intCast(nxt);
                    sj += 1;
                } else if (rt.node_param[cur] >= 0) {
                    const ce = ss + sln;
                    for (ss..ce) |cp| ph = @rem(ph * 131 + buf[cp], MOD_V);
                    cur = @intCast(rt.node_param[cur]);
                    sj += 1;
                } else if (rt.node_wild[cur] >= 0) {
                    while (sj < n_segs) {
                        const ce = seg_ends[sj];
                        for (seg_starts[sj]..ce) |cp| ph = @rem(ph * 131 + buf[cp], MOD_V);
                        sj += 1;
                    }
                    cur = @intCast(rt.node_wild[cur]);
                    break;
                } else {
                    dead = true;
                    break;
                }
            }

            var route_id: i64 = 0;
            var param_hash: i64 = 0;
            if (!dead) {
                const rid = rt.node_routes[cur * 5 + @as(usize, @intCast(mc))];
                if (rid > 0) {
                    route_id = rid;
                    param_hash = ph;
                }
            }

            var q_hash: i64 = 0;
            if (qpos) |qp0| {
                if (qp0 + 1 < sp2) {
                    var qp = qp0 + 1;
                    while (qp < sp2) {
                        var qe = qp;
                        while (qe < sp2 and buf[qe] != 38) qe += 1;
                        var eq: ?usize = null;
                        for (qp..qe) |qt| {
                            if (buf[qt] == 61) {
                                eq = qt;
                                break;
                            }
                        }
                        if (eq) |eqp| {
                            const kh = decodePctHash(buf, qp, eqp);
                            const vh = decodePctHash(buf, eqp + 1, qe);
                            q_hash = @rem(q_hash * 257 + kh * 17 + vh, MOD_V);
                        } else {
                            q_hash = @rem(q_hash * 257 + decodePctHash(buf, qp, qe), MOD_V);
                        }
                        qp = qe + 1;
                    }
                }
            }

            if (route_id > 0) matched += 1;
            const row = @rem(
                route_id * 1000003 + mc * 97 + param_hash * 7 + q_hash * 13 + content_len * 3 + hdr_cnt * 19 + req_id_hash,
                MOD_V,
            );
            ck = @rem(ck * 31 + row, MOD_V);
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ matched, ck });
    try writer.interface.flush();
}
