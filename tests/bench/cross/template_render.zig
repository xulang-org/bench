const std = @import("std");

const MOD_V: i64 = 1_000_000_007;

fn emitEsc(alloc: std.mem.Allocator, out: *std.ArrayList(u8), s: []const u8) !void {
    for (s) |ch| {
        switch (ch) {
            '&' => try out.appendSlice(alloc, "&amp;"),
            '<' => try out.appendSlice(alloc, "&lt;"),
            '>' => try out.appendSlice(alloc, "&gt;"),
            '"' => try out.appendSlice(alloc, "&quot;"),
            '\'' => try out.appendSlice(alloc, "&#39;"),
            else => try out.append(alloc, ch),
        }
    }
}

fn matchBytes(src: []const u8, s: usize, e: usize, pat: []const u8) bool {
    var a = s;
    var b = e;
    while (a < b and (src[a] == ' ' or src[a] == '\t')) a += 1;
    while (b > a and (src[b - 1] == ' ' or src[b - 1] == '\t')) b -= 1;
    return std.mem.eql(u8, src[a..b], pat);
}

fn varId(src: []const u8, s: usize, e: usize) usize {
    if (matchBytes(src, s, e, "title")) return 0;
    if (matchBytes(src, s, e, "badge")) return 1;
    if (matchBytes(src, s, e, "name")) return 2;
    if (matchBytes(src, s, e, "desc")) return 3;
    return 999;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const tmpl = "<div class=\"card\"><h1>{{title}}</h1>{{{badge}}}<ul>{%for item%}<li class=\"{%if featured%}hot{%else%}std{%endif%}\"><span>{{name}}</span><em>{{desc}}</em></li>{%endfor%}</ul></div>";
    const tlen = tmpl.len;

    const titles = [4][]const u8{
        "Xu <Fast> & Safe",
        "Bench \"Suite\" 'v1'",
        "Release & Notes <2026>",
        "Core / Engine",
    };
    const badges = [4][]const u8{
        "<b>PRO</b>",
        "<i>LTS</i>",
        "<span>NEW</span>",
        "<b>OK</b>",
    };
    const names = [8][]const u8{
        "Item <alpha> & 1",
        "Widget \"beta\"",
        "Node 'gamma' > 0",
        "Cache & Pool",
        "Router <v2>",
        "Codec \"lz4\"",
        "Parser 'ast'",
        "Engine <core>",
    };
    const descs = [4][]const u8{
        "a < b && c > d",
        "quote \"here\" & 'there'",
        "plain fast path",
        "x & y < z",
    };

    var op_kind: [64]u8 = undefined;
    var op_a: [64]usize = undefined;
    var op_b: [64]usize = undefined;
    var for_stack: [8]usize = undefined;
    var if_stack: [8]usize = undefined;
    var else_stack: [8]?usize = undefined;

    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(alloc);
    try out.ensureTotalCapacity(alloc, 2048);

    var total_bytes: i64 = 0;
    var ck: i64 = 0;

    for (0..400) |rnd| {
        var n_ops: usize = 0;
        var for_sp: usize = 0;
        var if_sp: usize = 0;
        var pos: usize = 0;
        while (pos < tlen) {
            var np = pos;
            while (np + 1 < tlen and !(tmpl[np] == '{' and (tmpl[np + 1] == '{' or tmpl[np + 1] == '%'))) {
                np += 1;
            }
            if (np + 1 >= tlen) np = tlen;
            if (np > pos) {
                op_kind[n_ops] = 0;
                op_a[n_ops] = pos;
                op_b[n_ops] = np - pos;
                n_ops += 1;
                pos = np;
            }
            if (pos >= tlen) break;
            if (tmpl[pos + 1] == '{') {
                if (pos + 2 < tlen and tmpl[pos + 2] == '{') {
                    var end = pos + 3;
                    while (!(tmpl[end] == '}' and tmpl[end + 1] == '}' and tmpl[end + 2] == '}')) end += 1;
                    op_kind[n_ops] = 2;
                    op_a[n_ops] = varId(tmpl, pos + 3, end);
                    op_b[n_ops] = 0;
                    n_ops += 1;
                    pos = end + 3;
                } else {
                    var end = pos + 2;
                    while (!(tmpl[end] == '}' and tmpl[end + 1] == '}')) end += 1;
                    op_kind[n_ops] = 1;
                    op_a[n_ops] = varId(tmpl, pos + 2, end);
                    op_b[n_ops] = 0;
                    n_ops += 1;
                    pos = end + 2;
                }
            } else {
                var end = pos + 2;
                while (!(tmpl[end] == '%' and tmpl[end + 1] == '}')) end += 1;
                const ts = pos + 2;
                if (matchBytes(tmpl, ts, end, "for item")) {
                    for_stack[for_sp] = n_ops;
                    for_sp += 1;
                    op_kind[n_ops] = 3;
                    op_a[n_ops] = 0;
                    op_b[n_ops] = 0;
                    n_ops += 1;
                } else if (matchBytes(tmpl, ts, end, "endfor")) {
                    for_sp -= 1;
                    const fidx = for_stack[for_sp];
                    op_kind[n_ops] = 4;
                    op_a[n_ops] = fidx + 1;
                    op_b[n_ops] = 0;
                    n_ops += 1;
                    op_a[fidx] = n_ops;
                } else if (matchBytes(tmpl, ts, end, "if featured")) {
                    if_stack[if_sp] = n_ops;
                    else_stack[if_sp] = null;
                    if_sp += 1;
                    op_kind[n_ops] = 5;
                    op_a[n_ops] = 0;
                    op_b[n_ops] = 0;
                    n_ops += 1;
                } else if (matchBytes(tmpl, ts, end, "else")) {
                    const eidx = n_ops;
                    op_kind[n_ops] = 6;
                    op_a[n_ops] = 0;
                    op_b[n_ops] = 0;
                    n_ops += 1;
                    const iidx = if_stack[if_sp - 1];
                    op_a[iidx] = eidx + 1;
                    else_stack[if_sp - 1] = eidx;
                } else if (matchBytes(tmpl, ts, end, "endif")) {
                    if_sp -= 1;
                    const iidx = if_stack[if_sp];
                    const eidx = else_stack[if_sp];
                    if (eidx) |ei| {
                        op_a[ei] = n_ops;
                    } else {
                        op_a[iidx] = n_ops;
                    }
                    op_kind[n_ops] = 7;
                    op_a[n_ops] = 0;
                    op_b[n_ops] = 0;
                    n_ops += 1;
                }
                pos = end + 2;
            }
        }

        for (0..25) |page| {
            const title_v = titles[(rnd + page) & 3];
            const badge_v = badges[(rnd * 3 + page) & 3];
            out.clearRetainingCapacity();
            var pc: usize = 0;
            var item_idx: usize = 0;
            const item_cnt: usize = 12;
            while (pc < n_ops) {
                const op = op_kind[pc];
                const a = op_a[pc];
                if (op == 0) {
                    try out.appendSlice(alloc, tmpl[a .. a + op_b[pc]]);
                    pc += 1;
                } else if (op == 1) {
                    if (a == 0) {
                        try emitEsc(alloc, &out, title_v);
                    } else if (a == 2) {
                        try emitEsc(alloc, &out, names[(page + item_idx + rnd) & 7]);
                    } else if (a == 3) {
                        try emitEsc(alloc, &out, descs[(page * 3 + item_idx + rnd) & 3]);
                    }
                    pc += 1;
                } else if (op == 2) {
                    if (a == 1) try out.appendSlice(alloc, badge_v);
                    pc += 1;
                } else if (op == 3) {
                    if (item_cnt == 0) {
                        pc = a;
                    } else {
                        item_idx = 0;
                        pc += 1;
                    }
                } else if (op == 4) {
                    item_idx += 1;
                    if (item_idx < item_cnt) {
                        pc = a;
                    } else {
                        pc += 1;
                    }
                } else if (op == 5) {
                    if (((rnd + page + item_idx) % 3) == 0) {
                        pc += 1;
                    } else {
                        pc = a;
                    }
                } else if (op == 6) {
                    pc = a;
                } else {
                    pc += 1;
                }
            }
            total_bytes += @intCast(out.items.len);
            var h: i64 = 0;
            for (out.items) |ch| {
                h = @rem(h * 131 + @as(i64, ch), MOD_V);
            }
            ck = @rem(ck * 31 + h, MOD_V);
        }
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_bytes, ck });
    try writer.interface.flush();
}
