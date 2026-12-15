const std = @import("std");

const NfaPool = struct {
    st_kind: std.ArrayList(i64) = .empty,
    st_out1: std.ArrayList(i64) = .empty,
    st_out2: std.ArrayList(i64) = .empty,
    p_st: std.ArrayList(i64) = .empty,
    p_wh: std.ArrayList(i64) = .empty,
    p_next: std.ArrayList(i64) = .empty,
    start_st: [6]i64 = @splat(0),
    match_st: [6]i64 = @splat(0),
    num_pats: usize = 0,

    fn deinit(self: *NfaPool, alloc: std.mem.Allocator) void {
        self.st_kind.deinit(alloc);
        self.st_out1.deinit(alloc);
        self.st_out2.deinit(alloc);
        self.p_st.deinit(alloc);
        self.p_wh.deinit(alloc);
        self.p_next.deinit(alloc);
    }

    fn addSt(self: *NfaPool, alloc: std.mem.Allocator, k: i64, o1: i64, o2: i64) !i64 {
        const idx: i64 = @intCast(self.st_kind.items.len);
        try self.st_kind.append(alloc, k);
        try self.st_out1.append(alloc, o1);
        try self.st_out2.append(alloc, o2);
        return idx;
    }

    fn newPatch(self: *NfaPool, alloc: std.mem.Allocator, si: i64, wh: i64) !i64 {
        const idx: i64 = @intCast(self.p_st.items.len);
        try self.p_st.append(alloc, si);
        try self.p_wh.append(alloc, wh);
        try self.p_next.append(alloc, -1);
        return idx;
    }

    fn appendPatch(self: *NfaPool, h1: i64, t1: i64, h2: i64) i64 {
        if (h1 == -1) return h2;
        if (h2 == -1) return h1;
        self.p_next.items[@intCast(t1)] = h2;
        return h1;
    }

    fn applyPatch(self: *NfaPool, head: i64, target: i64) void {
        var cur = head;
        while (cur != -1) {
            const cu: usize = @intCast(cur);
            const si: usize = @intCast(self.p_st.items[cu]);
            if (self.p_wh.items[cu] == 1) {
                self.st_out1.items[si] = target;
            } else {
                self.st_out2.items[si] = target;
            }
            cur = self.p_next.items[cu];
        }
    }
};

fn prec(op: i64) i64 {
    if (op == -3) return 1;
    if (op == -2) return 2;
    if (op == -4 or op == -5 or op == -6) return 3;
    return 0;
}

fn compilePattern(nfa: *NfaPool, alloc: std.mem.Allocator, pat: []const u8) !void {
    var toks: [256]i64 = undefined;
    var toks_len: usize = 0;
    var prev_atom = false;
    for (pat) |ch| {
        const c: i64 = ch;
        if (c == 40) {
            if (prev_atom) {
                toks[toks_len] = -2;
                toks_len += 1;
            }
            toks[toks_len] = -10;
            toks_len += 1;
            prev_atom = false;
        } else if (c == 41) {
            toks[toks_len] = -11;
            toks_len += 1;
            prev_atom = true;
        } else if (c == 124) {
            toks[toks_len] = -3;
            toks_len += 1;
            prev_atom = false;
        } else if (c == 42) {
            toks[toks_len] = -4;
            toks_len += 1;
            prev_atom = true;
        } else if (c == 43) {
            toks[toks_len] = -5;
            toks_len += 1;
            prev_atom = true;
        } else if (c == 63) {
            toks[toks_len] = -6;
            toks_len += 1;
            prev_atom = true;
        } else {
            if (prev_atom) {
                toks[toks_len] = -2;
                toks_len += 1;
            }
            toks[toks_len] = if (c == 46) -1 else c;
            toks_len += 1;
            prev_atom = true;
        }
    }

    var post: [256]i64 = undefined;
    var post_len: usize = 0;
    var ops: [256]i64 = undefined;
    var ops_len: usize = 0;
    for (0..toks_len) |i| {
        const t = toks[i];
        if (t >= 0 or t == -1) {
            post[post_len] = t;
            post_len += 1;
        } else if (t == -10) {
            ops[ops_len] = t;
            ops_len += 1;
        } else if (t == -11) {
            while (ops_len > 0 and ops[ops_len - 1] != -10) {
                ops_len -= 1;
                post[post_len] = ops[ops_len];
                post_len += 1;
            }
            if (ops_len > 0) ops_len -= 1;
        } else {
            const pt = prec(t);
            while (ops_len > 0 and ops[ops_len - 1] != -10 and prec(ops[ops_len - 1]) >= pt) {
                ops_len -= 1;
                post[post_len] = ops[ops_len];
                post_len += 1;
            }
            ops[ops_len] = t;
            ops_len += 1;
        }
    }
    while (ops_len > 0) {
        ops_len -= 1;
        post[post_len] = ops[ops_len];
        post_len += 1;
    }

    var fs: [256]i64 = undefined;
    var fh: [256]i64 = undefined;
    var ft: [256]i64 = undefined;
    var fsp: usize = 0;
    for (0..post_len) |i| {
        const t = post[i];
        if (t >= 0 or t == -1) {
            const s = try nfa.addSt(alloc, t, -1, -1);
            const p = try nfa.newPatch(alloc, s, 1);
            fs[fsp] = s;
            fh[fsp] = p;
            ft[fsp] = p;
            fsp += 1;
        } else if (t == -2) {
            fsp -= 1;
            const s2 = fs[fsp];
            const h2 = fh[fsp];
            const t2 = ft[fsp];
            fsp -= 1;
            const s1 = fs[fsp];
            const h1 = fh[fsp];
            nfa.applyPatch(h1, s2);
            fs[fsp] = s1;
            fh[fsp] = h2;
            ft[fsp] = t2;
            fsp += 1;
        } else if (t == -3) {
            fsp -= 1;
            const s2 = fs[fsp];
            const h2 = fh[fsp];
            const t2 = ft[fsp];
            fsp -= 1;
            const s1 = fs[fsp];
            const h1 = fh[fsp];
            const t1 = ft[fsp];
            const s = try nfa.addSt(alloc, -2, s1, s2);
            const hn = nfa.appendPatch(h1, t1, h2);
            fs[fsp] = s;
            fh[fsp] = hn;
            ft[fsp] = t2;
            fsp += 1;
        } else if (t == -6) {
            fsp -= 1;
            const s1 = fs[fsp];
            const h1 = fh[fsp];
            const t1 = ft[fsp];
            const s = try nfa.addSt(alloc, -2, s1, -1);
            const p = try nfa.newPatch(alloc, s, 2);
            const hn = nfa.appendPatch(h1, t1, p);
            fs[fsp] = s;
            fh[fsp] = hn;
            ft[fsp] = p;
            fsp += 1;
        } else if (t == -4) {
            fsp -= 1;
            const s1 = fs[fsp];
            const h1 = fh[fsp];
            const s = try nfa.addSt(alloc, -2, s1, -1);
            nfa.applyPatch(h1, s);
            const p = try nfa.newPatch(alloc, s, 2);
            fs[fsp] = s;
            fh[fsp] = p;
            ft[fsp] = p;
            fsp += 1;
        } else if (t == -5) {
            fsp -= 1;
            const s1 = fs[fsp];
            const h1 = fh[fsp];
            const s = try nfa.addSt(alloc, -2, s1, -1);
            nfa.applyPatch(h1, s);
            const p = try nfa.newPatch(alloc, s, 2);
            fs[fsp] = s1;
            fh[fsp] = p;
            ft[fsp] = p;
            fsp += 1;
        }
    }
    const m = try nfa.addSt(alloc, -3, -1, -1);
    nfa.applyPatch(fh[fsp - 1], m);
    nfa.start_st[nfa.num_pats] = fs[fsp - 1];
    nfa.match_st[nfa.num_pats] = m;
    nfa.num_pats += 1;
}

fn addState(
    nfa: *const NfaPool,
    vis: []i64,
    lst: []i64,
    lst_len: *usize,
    stk: []i64,
    s: i64,
    gen: i64,
) void {
    var sp: usize = 0;
    stk[sp] = s;
    sp += 1;
    while (sp > 0) {
        sp -= 1;
        const u = stk[sp];
        if (u < 0) continue;
        const uu: usize = @intCast(u);
        if (vis[uu] == gen) continue;
        vis[uu] = gen;
        if (nfa.st_kind.items[uu] == -2) {
            stk[sp] = nfa.st_out2.items[uu];
            sp += 1;
            stk[sp] = nfa.st_out1.items[uu];
            sp += 1;
        } else {
            lst[lst_len.*] = u;
            lst_len.* += 1;
        }
    }
}

fn nfaSearch(
    nfa: *const NfaPool,
    start: i64,
    match_st: i64,
    text: []const i64,
    vis: []i64,
    gen_box: *i64,
    cur: []i64,
    nxt: []i64,
    stk: []i64,
) bool {
    var gen = gen_box.* + 1;
    var cur_len: usize = 0;
    addState(nfa, vis, cur, &cur_len, stk, start, gen);
    if (vis[@intCast(match_st)] == gen) {
        gen_box.* = gen;
        return true;
    }
    for (text) |c| {
        gen += 1;
        var nxt_len: usize = 0;
        for (0..cur_len) |j| {
            const uu: usize = @intCast(cur[j]);
            const k = nfa.st_kind.items[uu];
            if (k == c or k == -1) {
                addState(nfa, vis, nxt, &nxt_len, stk, nfa.st_out1.items[uu], gen);
            }
        }
        addState(nfa, vis, nxt, &nxt_len, stk, start, gen);
        if (vis[@intCast(match_st)] == gen) {
            gen_box.* = gen;
            return true;
        }
        @memcpy(cur[0..nxt_len], nxt[0..nxt_len]);
        cur_len = nxt_len;
    }
    gen_box.* = gen;
    return false;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var nfa = NfaPool{};
    defer nfa.deinit(alloc);

    const patterns = [6][]const u8{
        "ab+c",
        "(a|ab)*cd",
        "x..y*z",
        "(foo|bar)+baz",
        "a(b|c)+d?",
        "k(m|n)*p+q",
    };
    for (patterns) |pat| {
        try compilePattern(&nfa, alloc, pat);
    }

    const tokens = [30][]const u8{
        "ab", "bc", "cd", "foo", "bar", "baz", "xyz", "x12y", "yz", "kmpq",
        "knppq", "abc", "abbc", "abd", "acd", "a", "b", "c", "d", "x",
        "y", "z", "k", "m", "n", "p", "q", "0", "_", "-",
    };

    const n_st = nfa.st_kind.items.len;
    const vis = try alloc.alloc(i64, n_st);
    defer alloc.free(vis);
    @memset(vis, 0);
    const cur = try alloc.alloc(i64, n_st);
    defer alloc.free(cur);
    const nxt = try alloc.alloc(i64, n_st);
    defer alloc.free(nxt);
    const stk = try alloc.alloc(i64, n_st * 2);
    defer alloc.free(stk);

    var gen_box: i64 = 0;
    var line: [256]i64 = undefined;

    var rng: i64 = 2463534242;
    var matches: i64 = 0;
    var weighted: i64 = 0;
    var li: i64 = 0;
    while (li < 6000) : (li += 1) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        const n_tok: usize = @intCast(8 + @rem(rng, 10));
        var tlen: usize = 0;
        for (0..n_tok) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const idx: usize = @intCast(@rem(rng, 30));
            const tok = tokens[idx];
            for (tok) |ch| {
                line[tlen] = ch;
                tlen += 1;
            }
        }
        for (0..6) |pi| {
            if (nfaSearch(&nfa, nfa.start_st[pi], nfa.match_st[pi], line[0..tlen], vis, &gen_box, cur, nxt, stk)) {
                matches += 1;
                weighted = @rem(weighted + (li + 1) * (@as(i64, @intCast(pi)) + 1), 1000000007);
            }
        }
    }

    var out_buf: [128]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ matches, weighted });
    try writer.interface.flush();
}
