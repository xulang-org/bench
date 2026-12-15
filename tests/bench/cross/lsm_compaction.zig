const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn lessRec(k1: i64, s1: i64, k2: i64, s2: i64) bool {
    if (k1 != k2) {
        return k1 < k2;
    }
    return s1 > s2;
}

fn swapRun(rk: []i64, rs: []i64, rv: []i64, rt: []i64, a: usize, b: usize) void {
    const tk = rk[a];
    rk[a] = rk[b];
    rk[b] = tk;
    const ts = rs[a];
    rs[a] = rs[b];
    rs[b] = ts;
    const tv = rv[a];
    rv[a] = rv[b];
    rv[b] = tv;
    const tt = rt[a];
    rt[a] = rt[b];
    rt[b] = tt;
}

fn siftMaxRun(rk: []i64, rs: []i64, rv: []i64, rt: []i64, start: usize, n: usize) void {
    var i = start;
    while (true) {
        const l = i * 2 + 1;
        if (l >= n) {
            break;
        }
        var best = l;
        const r = l + 1;
        if (r < n and lessRec(rk[best], rs[best], rk[r], rs[r])) {
            best = r;
        }
        if (lessRec(rk[i], rs[i], rk[best], rs[best])) {
            swapRun(rk, rs, rv, rt, i, best);
            i = best;
        } else {
            break;
        }
    }
}

fn heapsortRun(rk: []i64, rs: []i64, rv: []i64, rt: []i64, n: usize) void {
    if (n >= 2) {
        var start: usize = n / 2;
        while (start > 0) {
            start -= 1;
            siftMaxRun(rk, rs, rv, rt, start, n);
        }
    }
    var end: usize = n - 1;
    while (end > 0) : (end -= 1) {
        swapRun(rk, rs, rv, rt, 0, end);
        siftMaxRun(rk, rs, rv, rt, 0, end);
    }
}

fn heapLess(all_k: []const i64, all_s: []const i64, run_pos: []const usize, ra: usize, rb: usize) bool {
    const pa = run_pos[ra];
    const pb = run_pos[rb];
    return lessRec(all_k[pa], all_s[pa], all_k[pb], all_s[pb]);
}

fn siftMinMerge(heap: []usize, hsz: usize, all_k: []const i64, all_s: []const i64, run_pos: []const usize) void {
    var i: usize = 0;
    while (true) {
        const l = i * 2 + 1;
        if (l >= hsz) {
            break;
        }
        var best = l;
        const rr = l + 1;
        if (rr < hsz and heapLess(all_k, all_s, run_pos, heap[rr], heap[best])) {
            best = rr;
        }
        if (heapLess(all_k, all_s, run_pos, heap[best], heap[i])) {
            const tmp = heap[i];
            heap[i] = heap[best];
            heap[best] = tmp;
            i = best;
        } else {
            break;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    var rng: i64 = 555_123_456;
    var global_seq: i64 = 1;
    var l1_k: []i64 = &.{};
    var l1_v: []i64 = &.{};
    defer if (l1_k.len > 0) alloc.free(l1_k);
    defer if (l1_v.len > 0) alloc.free(l1_v);
    var n_l1: usize = 0;
    var hits: i64 = 0;
    var ck: i64 = 0;

    const rk = try alloc.alloc(i64, 12000);
    defer alloc.free(rk);
    const rs = try alloc.alloc(i64, 12000);
    defer alloc.free(rs);
    const rv = try alloc.alloc(i64, 12000);
    defer alloc.free(rv);
    const rt = try alloc.alloc(i64, 12000);
    defer alloc.free(rt);

    const max_all: usize = 140000;
    const all_k = try alloc.alloc(i64, max_all);
    defer alloc.free(all_k);
    const all_s = try alloc.alloc(i64, max_all);
    defer alloc.free(all_s);
    const all_v = try alloc.alloc(i64, max_all);
    defer alloc.free(all_v);
    const all_t = try alloc.alloc(i64, max_all);
    defer alloc.free(all_t);

    for (0..4) |_| {
        var all_len: usize = 0;
        var run_pos: [9]usize = undefined;
        var run_end: [9]usize = undefined;
        var nruns: usize = 0;

        for (0..8) |_| {
            for (0..12000) |j| {
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const k = @rem(rng, 40000);
                rng = (rng * 1103515245 + 12345) & 2147483647;
                const tomb: i64 = if (@rem(rng, 10) == 0) 1 else 0;
                var val: i64 = 0;
                if (tomb == 0) {
                    rng = (rng * 1103515245 + 12345) & 2147483647;
                    val = 1 + @rem(rng, 100000);
                }
                rk[j] = k;
                rs[j] = global_seq;
                rv[j] = val;
                rt[j] = tomb;
                global_seq += 1;
            }
            heapsortRun(rk, rs, rv, rt, 12000);
            const st = all_len;
            var prev_k: i64 = -1;
            for (0..12000) |j| {
                if (rk[j] != prev_k) {
                    all_k[all_len] = rk[j];
                    all_s[all_len] = rs[j];
                    all_v[all_len] = rv[j];
                    all_t[all_len] = rt[j];
                    all_len += 1;
                    prev_k = rk[j];
                }
            }
            run_pos[nruns] = st;
            run_end[nruns] = all_len;
            nruns += 1;
        }

        if (n_l1 > 0) {
            const st = all_len;
            for (0..n_l1) |j| {
                all_k[all_len] = l1_k[j];
                all_s[all_len] = 0;
                all_v[all_len] = l1_v[j];
                all_t[all_len] = 0;
                all_len += 1;
            }
            run_pos[nruns] = st;
            run_end[nruns] = all_len;
            nruns += 1;
        }

        var heap: [9]usize = undefined;
        var hsz: usize = 0;
        for (0..nruns) |r| {
            if (run_pos[r] < run_end[r]) {
                heap[hsz] = r;
                var hi = hsz;
                hsz += 1;
                while (hi > 0) {
                    const p = (hi - 1) >> 1;
                    if (heapLess(all_k, all_s, &run_pos, heap[hi], heap[p])) {
                        const tmp = heap[hi];
                        heap[hi] = heap[p];
                        heap[p] = tmp;
                        hi = p;
                    } else {
                        break;
                    }
                }
            }
        }

        const new_k = try alloc.alloc(i64, 40000);
        const new_v = try alloc.alloc(i64, 40000);
        var new_len: usize = 0;
        var last_k: i64 = -1;
        while (hsz > 0) {
            const top_r = heap[0];
            const pos = run_pos[top_r];
            const k = all_k[pos];
            const v = all_v[pos];
            const t = all_t[pos];
            run_pos[top_r] = pos + 1;
            if (run_pos[top_r] < run_end[top_r]) {
                siftMinMerge(&heap, hsz, all_k, all_s, &run_pos);
            } else {
                hsz -= 1;
                if (hsz > 0) {
                    heap[0] = heap[hsz];
                    siftMinMerge(&heap, hsz, all_k, all_s, &run_pos);
                }
            }
            if (k != last_k) {
                last_k = k;
                if (t == 0) {
                    new_k[new_len] = k;
                    new_v[new_len] = v;
                    new_len += 1;
                }
            }
        }

        if (l1_k.len > 0) alloc.free(l1_k);
        if (l1_v.len > 0) alloc.free(l1_v);
        l1_k = new_k;
        l1_v = new_v;
        n_l1 = new_len;
        ck = @rem(ck * 37 + @as(i64, @intCast(n_l1)), MOD_V);

        for (0..60000) |_| {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            const qk = @rem(rng, 40000);
            var lo: usize = 0;
            var hi: usize = n_l1;
            while (lo < hi) {
                const mid = (lo + hi) >> 1;
                if (l1_k[mid] < qk) {
                    lo = mid + 1;
                } else {
                    hi = mid;
                }
            }
            if (lo < n_l1 and l1_k[lo] == qk) {
                hits += 1;
                ck = @rem(ck * 31 + l1_v[lo], MOD_V);
            }
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ hits, ck });
    try writer.interface.flush();
}
