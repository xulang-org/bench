const std = @import("std");

const MAX_N: usize = 2048;
const MAX_E: usize = 8192;

const HavlakCFG = struct {
    out_head: [MAX_N]i32,
    out_to: [MAX_E]i32,
    out_next: [MAX_E]i32,
    out_cnt: i32,
    in_head: [MAX_N]i32,
    in_from: [MAX_E]i32,
    in_next: [MAX_E]i32,
    in_cnt: i32,
    n_nodes: i32,
};

fn addEdge(cfg: *HavlakCFG, u: i32, v: i32) void {
    const oe = cfg.out_cnt;
    cfg.out_cnt += 1;
    const oe_u: usize = @intCast(oe);
    const u_u: usize = @intCast(u);
    cfg.out_to[oe_u] = v;
    cfg.out_next[oe_u] = cfg.out_head[u_u];
    cfg.out_head[u_u] = oe;

    const ie = cfg.in_cnt;
    cfg.in_cnt += 1;
    const ie_u: usize = @intCast(ie);
    const v_u: usize = @intCast(v);
    cfg.in_from[ie_u] = u;
    cfg.in_next[ie_u] = cfg.in_head[v_u];
    cfg.in_head[v_u] = ie;

    if (u + 1 > cfg.n_nodes) cfg.n_nodes = u + 1;
    if (v + 1 > cfg.n_nodes) cfg.n_nodes = v + 1;
}

fn buildDiamond(cfg: *HavlakCFG, s: i32) i32 {
    addEdge(cfg, s, s + 1);
    addEdge(cfg, s, s + 2);
    addEdge(cfg, s + 1, s + 3);
    addEdge(cfg, s + 2, s + 3);
    return s + 3;
}

fn buildStraight(cfg: *HavlakCFG, s: i32, n: i32) i32 {
    var i: i32 = 0;
    while (i < n) : (i += 1) {
        addEdge(cfg, s + i, s + i + 1);
    }
    return s + n;
}

fn buildBaseLoop(cfg: *HavlakCFG, from_n: i32) i32 {
    const header = buildStraight(cfg, from_n, 1);
    const d1 = buildDiamond(cfg, header);
    const d11 = buildStraight(cfg, d1, 1);
    const d2 = buildDiamond(cfg, d11);
    const footer = buildStraight(cfg, d2, 1);
    addEdge(cfg, d2, d11);
    addEdge(cfg, d1, header);
    addEdge(cfg, footer, from_n);
    return buildStraight(cfg, footer, 1);
}

fn ufFind(uf: []i32, x: i32) i32 {
    var r = x;
    while (uf[@intCast(r)] != r) {
        r = uf[@intCast(r)];
    }
    var c = x;
    while (c != r) {
        const c_u: usize = @intCast(c);
        const nx = uf[c_u];
        uf[c_u] = r;
        c = nx;
    }
    return r;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const mod_v: i64 = 1000000007;

    const cfg = try alloc.create(HavlakCFG);
    defer alloc.destroy(cfg);
    cfg.out_cnt = 0;
    cfg.in_cnt = 0;
    cfg.n_nodes = 0;
    @memset(&cfg.out_head, -1);
    @memset(&cfg.in_head, -1);
    @memset(&cfg.out_next, -1);
    @memset(&cfg.in_next, -1);

    addEdge(cfg, 0, 2);
    for (0..8) |_| {
        var cur: i32 = 2;
        for (0..6) |_| {
            cur = buildBaseLoop(cfg, cur);
        }
        const ns = cfg.n_nodes;
        addEdge(cfg, cur, ns);
        const d = buildDiamond(cfg, ns);
        addEdge(cfg, d, 3);
    }
    addEdge(cfg, cfg.n_nodes - 1, 1);

    const n: usize = @intCast(cfg.n_nodes);
    const number = try alloc.alloc(i32, n);
    defer alloc.free(number);
    const nodes_by_dfs = try alloc.alloc(i32, n);
    defer alloc.free(nodes_by_dfs);
    const last_dfs = try alloc.alloc(i32, n);
    defer alloc.free(last_dfs);
    const header = try alloc.alloc(i32, n);
    defer alloc.free(header);
    const node_type = try alloc.alloc(i32, n);
    defer alloc.free(node_type);
    const uf = try alloc.alloc(i32, n);
    defer alloc.free(uf);
    const dfs_stk_node = try alloc.alloc(i32, n);
    defer alloc.free(dfs_stk_node);
    const dfs_stk_edge = try alloc.alloc(i32, n);
    defer alloc.free(dfs_stk_edge);
    const work = try alloc.alloc(i32, n);
    defer alloc.free(work);
    const pool_mark = try alloc.alloc(i32, n);
    defer alloc.free(pool_mark);
    const bp_head = try alloc.alloc(i32, n);
    defer alloc.free(bp_head);
    const nbp_head = try alloc.alloc(i32, n);
    defer alloc.free(nbp_head);
    const bp_val = try alloc.alloc(i32, MAX_E);
    defer alloc.free(bp_val);
    const bp_next = try alloc.alloc(i32, MAX_E);
    defer alloc.free(bp_next);
    const nbp_val = try alloc.alloc(i32, MAX_E);
    defer alloc.free(nbp_val);
    const nbp_next = try alloc.alloc(i32, MAX_E);
    defer alloc.free(nbp_next);

    var total_loops: i64 = 0;
    var ck: i64 = 0;
    for (0..500) |_| {
        for (0..n) |i| {
            number[i] = -1;
            last_dfs[i] = -1;
            header[i] = 0;
            node_type[i] = 1;
            uf[i] = @intCast(i);
            bp_head[i] = -1;
            nbp_head[i] = -1;
            pool_mark[i] = 0;
        }
        node_type[0] = 0;
        number[0] = 0;
        nodes_by_dfs[0] = 0;
        var dfs_cnt: i32 = 1;
        var sp: usize = 1;
        dfs_stk_node[0] = 0;
        dfs_stk_edge[0] = cfg.out_head[0];
        while (sp > 0) {
            const u = dfs_stk_node[sp - 1];
            const e = dfs_stk_edge[sp - 1];
            if (e != -1) {
                const e_u: usize = @intCast(e);
                dfs_stk_edge[sp - 1] = cfg.out_next[e_u];
                const v = cfg.out_to[e_u];
                const v_u: usize = @intCast(v);
                if (number[v_u] == -1) {
                    number[v_u] = dfs_cnt;
                    nodes_by_dfs[@intCast(dfs_cnt)] = v;
                    dfs_cnt += 1;
                    dfs_stk_node[sp] = v;
                    dfs_stk_edge[sp] = cfg.out_head[v_u];
                    sp += 1;
                }
            } else {
                last_dfs[@intCast(u)] = dfs_cnt - 1;
                sp -= 1;
            }
        }

        var bp_cnt: i32 = 0;
        var nbp_cnt: i32 = 0;
        var w_dfs: i32 = 0;
        while (w_dfs < dfs_cnt) : (w_dfs += 1) {
            const w_dfs_u: usize = @intCast(w_dfs);
            const w = nodes_by_dfs[w_dfs_u];
            const w_u: usize = @intCast(w);
            var ie = cfg.in_head[w_u];
            while (ie != -1) {
                const ie_u: usize = @intCast(ie);
                const v = cfg.in_from[ie_u];
                const v_u: usize = @intCast(v);
                if (number[v_u] != -1) {
                    const vn = number[v_u];
                    if (w_dfs <= vn and vn <= last_dfs[w_u]) {
                        const bc: usize = @intCast(bp_cnt);
                        bp_val[bc] = vn;
                        bp_next[bc] = bp_head[w_dfs_u];
                        bp_head[w_dfs_u] = bp_cnt;
                        bp_cnt += 1;
                    } else {
                        const nbc: usize = @intCast(nbp_cnt);
                        nbp_val[nbc] = vn;
                        nbp_next[nbc] = nbp_head[w_dfs_u];
                        nbp_head[w_dfs_u] = nbp_cnt;
                        nbp_cnt += 1;
                    }
                }
                ie = cfg.in_next[ie_u];
            }
        }

        var loops_found: i64 = 0;
        var mark_gen: i32 = 0;
        w_dfs = dfs_cnt - 1;
        while (w_dfs >= 0) : (w_dfs -= 1) {
            const w_dfs_u: usize = @intCast(w_dfs);
            var node_pool_cnt: usize = 0;
            var be = bp_head[w_dfs_u];
            while (be != -1) {
                const be_u: usize = @intCast(be);
                const v_dfs = bp_val[be_u];
                if (v_dfs != w_dfs) {
                    mark_gen += 1;
                    work[node_pool_cnt] = ufFind(uf, v_dfs);
                    node_pool_cnt += 1;
                } else {
                    node_type[w_dfs_u] = 3;
                }
                be = bp_next[be_u];
            }
            if (node_pool_cnt > 0) {
                mark_gen += 1;
                var wl_len: usize = 0;
                for (0..node_pool_cnt) |pi| {
                    const nd = work[pi];
                    const nd_u: usize = @intCast(nd);
                    if (pool_mark[nd_u] != mark_gen) {
                        pool_mark[nd_u] = mark_gen;
                        work[wl_len] = nd;
                        wl_len += 1;
                    }
                }
                node_type[w_dfs_u] = 2;
                var wi: usize = 0;
                while (wi < wl_len) : (wi += 1) {
                    const x: usize = @intCast(work[wi]);
                    var ne = nbp_head[x];
                    while (ne != -1) {
                        const ne_u: usize = @intCast(ne);
                        const y = ufFind(uf, nbp_val[ne_u]);
                        const y_u: usize = @intCast(y);
                        if (y < w_dfs or y > last_dfs[w_dfs_u]) {
                            node_type[w_dfs_u] = 4;
                        } else if (y != w_dfs and pool_mark[y_u] != mark_gen) {
                            pool_mark[y_u] = mark_gen;
                            work[wl_len] = y;
                            wl_len += 1;
                        }
                        ne = nbp_next[ne_u];
                    }
                }
                for (0..wl_len) |pi| {
                    const nd_u: usize = @intCast(work[pi]);
                    header[nd_u] = w_dfs;
                    uf[nd_u] = w_dfs;
                }
                loops_found += 1;
            } else if (node_type[w_dfs_u] == 3) {
                loops_found += 1;
            }
        }
        total_loops += loops_found;
        var h: i64 = loops_found;
        for (0..@intCast(dfs_cnt)) |i| {
            h = @rem(h * 131 + @as(i64, header[i]) * 7 + node_type[i], mod_v);
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_loops, ck });
    try writer.interface.flush();
}
