const std = @import("std");

const MOD_V: i64 = 1_000_000_007;
const N_VERTS: usize = 512;
const SRC: usize = 0;
const SINK: usize = 511;
const LAYERS: usize = 15;
const PER: usize = 34;
const INF_CAP: i64 = 1_000_000_000_000;
const MAX_EDGES: usize = 6600;

const Dinic = struct {
    head: [N_VERTS]i32 = @splat(-1),
    to: [MAX_EDGES]usize = @splat(0),
    cap: [MAX_EDGES]i64 = @splat(0),
    nxt: [MAX_EDGES]i32 = @splat(-1),
    level: [N_VERTS]i32 = @splat(-1),
    q: [N_VERTS]usize = @splat(0),
    cur: [N_VERTS]i32 = @splat(-1),
    ecnt: usize = 0,

    fn addEdge(self: *Dinic, u: usize, v: usize, c: i64) void {
        const e = self.ecnt;
        self.to[e] = v;
        self.cap[e] = c;
        self.nxt[e] = self.head[u];
        self.head[u] = @intCast(e);
        const e2 = e + 1;
        self.to[e2] = u;
        self.cap[e2] = 0;
        self.nxt[e2] = self.head[v];
        self.head[v] = @intCast(e2);
        self.ecnt = e + 2;
    }

    fn dfs(self: *Dinic, u: usize, pushed: i64) i64 {
        if (u == SINK or pushed == 0) return pushed;
        var e = self.cur[u];
        while (e != -1) {
            self.cur[u] = e;
            const eu: usize = @intCast(e);
            if (self.cap[eu] > 0) {
                const v = self.to[eu];
                if (self.level[v] == self.level[u] + 1) {
                    const mn = if (pushed < self.cap[eu]) pushed else self.cap[eu];
                    const tr = self.dfs(v, mn);
                    if (tr > 0) {
                        self.cap[eu] -= tr;
                        self.cap[eu ^ 1] += tr;
                        return tr;
                    }
                }
            }
            e = self.nxt[eu];
        }
        return 0;
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = std.heap.page_allocator;
    const d = try alloc.create(Dinic);
    defer alloc.destroy(d);
    d.* = .{};

    var total_flow: i64 = 0;
    var ck: i64 = 0;

    var g: i64 = 0;
    while (g < 64) : (g += 1) {
        var rng: i64 = (1234567 + g * 1000003) & 2147483647;
        d.ecnt = 0;
        @memset(&d.head, -1);

        var j: usize = 0;
        while (j < PER) : (j += 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            d.addEdge(SRC, 1 + j, 80 + @rem(rng >> 8, 320));
        }

        var layer: usize = 0;
        while (layer < LAYERS) : (layer += 1) {
            const base = 1 + layer * PER;
            j = 0;
            while (j < PER) : (j += 1) {
                const u = base + j;
                if (layer + 1 < LAYERS) {
                    const nbase = 1 + (layer + 1) * PER;
                    var k: usize = 0;
                    while (k < 5) : (k += 1) {
                        rng = (rng * 1103515245 + 12345) & 2147483647;
                        const dst = (j + k * 7 + @as(usize, @intCast(@rem(rng >> 16, 5)))) % PER;
                        d.addEdge(u, nbase + dst, 12 + @rem(rng >> 8, 110));
                    }
                }
                if (layer + 2 < LAYERS and (j & 1) == 0) {
                    const sbase = 1 + (layer + 2) * PER;
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    const dst = (j + 11 + @as(usize, @intCast(@rem(rng >> 16, 7)))) % PER;
                    d.addEdge(u, sbase + dst, 15 + @rem(rng >> 8, 60));
                }
                rng = (rng * 1103515245 + 12345) & 2147483647;
                d.addEdge(u, base + ((j + 1) % PER), 5 + @rem(rng >> 8, 45));
            }
        }

        const lbase = 1 + (LAYERS - 1) * PER;
        j = 0;
        while (j < PER) : (j += 1) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            d.addEdge(lbase + j, SINK, 80 + @rem(rng >> 8, 320));
        }

        var flow: i64 = 0;
        var phases: i64 = 0;
        while (true) {
            @memset(&d.level, -1);
            d.level[SRC] = 0;
            var qh: usize = 0;
            var qt: usize = 1;
            d.q[0] = SRC;
            while (qh < qt) {
                const u = d.q[qh];
                qh += 1;
                var e = d.head[u];
                while (e != -1) {
                    const eu: usize = @intCast(e);
                    if (d.cap[eu] > 0) {
                        const v = d.to[eu];
                        if (d.level[v] < 0) {
                            d.level[v] = d.level[u] + 1;
                            d.q[qt] = v;
                            qt += 1;
                        }
                    }
                    e = d.nxt[eu];
                }
            }
            if (d.level[SINK] < 0) break;
            phases += 1;
            @memcpy(&d.cur, &d.head);
            while (true) {
                const p = d.dfs(SRC, INF_CAP);
                if (p == 0) break;
                flow += p;
            }
        }
        total_flow += flow;
        ck = @rem(ck * 31 + flow * 17 + phases * 7, MOD_V);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_flow, ck });
    try writer.interface.flush();
}
