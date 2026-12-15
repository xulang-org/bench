const std = @import("std");

inline fn emitStr(out: []u8, n: *usize, s: []const u8) void {
    @memcpy(out[n.* .. n.* + s.len], s);
    n.* += s.len;
}

inline fn emitEscaped(out: []u8, n: *usize, b: u8) void {
    if (b == '&') {
        emitStr(out, n, "&amp;");
    } else if (b == '<') {
        emitStr(out, n, "&lt;");
    } else if (b == '>') {
        emitStr(out, n, "&gt;");
    } else if (b == '"') {
        emitStr(out, n, "&quot;");
    } else {
        out[n.*] = b;
        n.* += 1;
    }
}

fn emitInline(src: []const u8, beg: usize, end_p: usize, out: []u8, n: *usize) void {
    var i = beg;
    while (i < end_p) {
        const b = src[i];
        if (b == '`') {
            var j = i + 1;
            while (j < end_p and src[j] != '`') j += 1;
            if (j < end_p) {
                emitStr(out, n, "<code>");
                for (i + 1..j) |k| emitEscaped(out, n, src[k]);
                emitStr(out, n, "</code>");
                i = j + 1;
            } else {
                emitEscaped(out, n, b);
                i += 1;
            }
        } else if (b == '*' and i + 1 < end_p and src[i + 1] == '*') {
            var j = i + 2;
            while (j + 1 < end_p and !(src[j] == '*' and src[j + 1] == '*')) j += 1;
            if (j + 1 < end_p) {
                emitStr(out, n, "<strong>");
                for (i + 2..j) |k| emitEscaped(out, n, src[k]);
                emitStr(out, n, "</strong>");
                i = j + 2;
            } else {
                emitEscaped(out, n, b);
                i += 1;
            }
        } else if (b == '*') {
            var j = i + 1;
            while (j < end_p and src[j] != '*') j += 1;
            if (j < end_p) {
                emitStr(out, n, "<em>");
                for (i + 1..j) |k| emitEscaped(out, n, src[k]);
                emitStr(out, n, "</em>");
                i = j + 1;
            } else {
                emitEscaped(out, n, b);
                i += 1;
            }
        } else if (b == '[') {
            var rb = i + 1;
            while (rb < end_p and src[rb] != ']') rb += 1;
            if (rb + 2 < end_p and src[rb + 1] == '(') {
                var rp = rb + 2;
                while (rp < end_p and src[rp] != ')') rp += 1;
                if (rp < end_p) {
                    emitStr(out, n, "<a href=\"");
                    for (rb + 2..rp) |k| emitEscaped(out, n, src[k]);
                    emitStr(out, n, "\">");
                    for (i + 1..rb) |k| emitEscaped(out, n, src[k]);
                    emitStr(out, n, "</a>");
                    i = rp + 1;
                } else {
                    emitEscaped(out, n, b);
                    i += 1;
                }
            } else {
                emitEscaped(out, n, b);
                i += 1;
            }
        } else {
            emitEscaped(out, n, b);
            i += 1;
        }
    }
}

pub fn main(init: std.process.Init) !void {
    const mod_v: i64 = 1000000007;
    const chunk =
        "# Section Heading & Overview\n\n" ++
        "This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n" ++
        "> Quote with **strong** & \"escaped\" characters <tag>.\n\n" ++
        "- First list item with `x < y`\n" ++
        "- Second list item with *italic* and [link](https://example.com)\n" ++
        "- Third item with normal prose & numbers 12345\n\n" ++
        "---\n\n" ++
        "```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n" ++
        "## Subsection Details\n" ++
        "Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n";
    const dlen: usize = 32768;
    const doc = try init.gpa.alloc(u8, dlen);
    defer init.gpa.free(doc);
    const out = try init.gpa.alloc(u8, dlen * 3);
    defer init.gpa.free(out);

    var filled: usize = 0;
    while (filled < dlen) {
        const take = @min(dlen - filled, chunk.len);
        @memcpy(doc[filled .. filled + take], chunk[0..take]);
        filled += take;
    }

    var total_html: i64 = 0;
    var ck: i64 = 0;
    for (0..40) |_| {
        var n: usize = 0;
        var pos: usize = 0;
        var in_code = false;
        var in_list = false;
        while (pos < dlen) {
            var eol = pos;
            while (eol < dlen and doc[eol] != '\n') eol += 1;
            const llen = eol - pos;
            if (in_code) {
                if (llen >= 3 and doc[pos] == '`' and doc[pos + 1] == '`' and doc[pos + 2] == '`') {
                    emitStr(out, &n, "</code></pre>\n");
                    in_code = false;
                } else {
                    for (pos..eol) |k| emitEscaped(out, &n, doc[k]);
                    out[n] = '\n';
                    n += 1;
                }
            } else if (llen == 0) {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
            } else if (llen >= 3 and doc[pos] == '`' and doc[pos + 1] == '`' and doc[pos + 2] == '`') {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
                emitStr(out, &n, "<pre><code>");
                in_code = true;
            } else if (llen == 3 and doc[pos] == '-' and doc[pos + 1] == '-' and doc[pos + 2] == '-') {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
                emitStr(out, &n, "<hr/>\n");
            } else if (doc[pos] == '#') {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
                var lvl: usize = 0;
                while (pos + lvl < eol and doc[pos + lvl] == '#' and lvl < 6) lvl += 1;
                var tbeg = pos + lvl;
                if (tbeg < eol and doc[tbeg] == ' ') tbeg += 1;
                emitStr(out, &n, "<h");
                out[n] = @intCast('0' + lvl);
                out[n + 1] = '>';
                n += 2;
                emitInline(doc, tbeg, eol, out, &n);
                emitStr(out, &n, "</h");
                out[n] = @intCast('0' + lvl);
                out[n + 1] = '>';
                out[n + 2] = '\n';
                n += 3;
            } else if (llen >= 2 and doc[pos] == '>' and doc[pos + 1] == ' ') {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
                emitStr(out, &n, "<blockquote>");
                emitInline(doc, pos + 2, eol, out, &n);
                emitStr(out, &n, "</blockquote>\n");
            } else if (llen >= 2 and doc[pos] == '-' and doc[pos + 1] == ' ') {
                if (!in_list) {
                    emitStr(out, &n, "<ul>\n");
                    in_list = true;
                }
                emitStr(out, &n, "<li>");
                emitInline(doc, pos + 2, eol, out, &n);
                emitStr(out, &n, "</li>\n");
            } else {
                if (in_list) {
                    emitStr(out, &n, "</ul>\n");
                    in_list = false;
                }
                emitStr(out, &n, "<p>");
                emitInline(doc, pos, eol, out, &n);
                emitStr(out, &n, "</p>\n");
            }
            pos = if (eol < dlen) eol + 1 else dlen;
        }
        if (in_list) emitStr(out, &n, "</ul>\n");
        if (in_code) emitStr(out, &n, "</code></pre>\n");
        total_html += @intCast(n);
        var h: i64 = @intCast(n);
        var i: usize = 0;
        while (i < n) : (i += 8) {
            h = @rem(h * 131 + @as(i64, out[i]), mod_v);
        }
        ck = @rem(ck * 31 + h, mod_v);
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ total_html, ck });
    try writer.interface.flush();
}
