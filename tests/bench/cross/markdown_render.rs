#[inline]
fn emit_escaped(out: &mut Vec<u8>, b: u8) {
    match b {
        b'&' => out.extend_from_slice(b"&amp;"),
        b'<' => out.extend_from_slice(b"&lt;"),
        b'>' => out.extend_from_slice(b"&gt;"),
        b'"' => out.extend_from_slice(b"&quot;"),
        _ => out.push(b),
    }
}

fn emit_inline(src: &[u8], beg: usize, end_p: usize, out: &mut Vec<u8>) {
    let mut i = beg;
    while i < end_p {
        let b = src[i];
        if b == b'`' {
            let mut j = i + 1;
            while j < end_p && src[j] != b'`' {
                j += 1;
            }
            if j < end_p {
                out.extend_from_slice(b"<code>");
                for &x in &src[i + 1..j] {
                    emit_escaped(out, x);
                }
                out.extend_from_slice(b"</code>");
                i = j + 1;
            } else {
                emit_escaped(out, b);
                i += 1;
            }
        } else if b == b'*' && i + 1 < end_p && src[i + 1] == b'*' {
            let mut j = i + 2;
            while j + 1 < end_p && !(src[j] == b'*' && src[j + 1] == b'*') {
                j += 1;
            }
            if j + 1 < end_p {
                out.extend_from_slice(b"<strong>");
                for &x in &src[i + 2..j] {
                    emit_escaped(out, x);
                }
                out.extend_from_slice(b"</strong>");
                i = j + 2;
            } else {
                emit_escaped(out, b);
                i += 1;
            }
        } else if b == b'*' {
            let mut j = i + 1;
            while j < end_p && src[j] != b'*' {
                j += 1;
            }
            if j < end_p {
                out.extend_from_slice(b"<em>");
                for &x in &src[i + 1..j] {
                    emit_escaped(out, x);
                }
                out.extend_from_slice(b"</em>");
                i = j + 1;
            } else {
                emit_escaped(out, b);
                i += 1;
            }
        } else if b == b'[' {
            let mut rb = i + 1;
            while rb < end_p && src[rb] != b']' {
                rb += 1;
            }
            if rb + 2 < end_p && src[rb + 1] == b'(' {
                let mut rp = rb + 2;
                while rp < end_p && src[rp] != b')' {
                    rp += 1;
                }
                if rp < end_p {
                    out.extend_from_slice(b"<a href=\"");
                    for &x in &src[rb + 2..rp] {
                        emit_escaped(out, x);
                    }
                    out.extend_from_slice(b"\">");
                    for &x in &src[i + 1..rb] {
                        emit_escaped(out, x);
                    }
                    out.extend_from_slice(b"</a>");
                    i = rp + 1;
                } else {
                    emit_escaped(out, b);
                    i += 1;
                }
            } else {
                emit_escaped(out, b);
                i += 1;
            }
        } else {
            emit_escaped(out, b);
            i += 1;
        }
    }
}

fn main() {
    let mod_v: i64 = 1_000_000_007;
    let chunk = concat!(
        "# Section Heading & Overview\n\n",
        "This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n",
        "> Quote with **strong** & \"escaped\" characters <tag>.\n\n",
        "- First list item with `x < y`\n",
        "- Second list item with *italic* and [link](https://example.com)\n",
        "- Third item with normal prose & numbers 12345\n\n",
        "---\n\n",
        "```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n",
        "## Subsection Details\n",
        "Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n"
    ).as_bytes();

    let dlen = 32768usize;
    let mut doc = Vec::with_capacity(dlen);
    while doc.len() < dlen {
        let take = (dlen - doc.len()).min(chunk.len());
        doc.extend_from_slice(&chunk[..take]);
    }
    let mut out = Vec::with_capacity(dlen * 3);
    let (mut total_html, mut ck) = (0i64, 0i64);

    for _ in 0..40 {
        out.clear();
        let (mut pos, mut in_code, mut in_list) = (0usize, false, false);
        while pos < dlen {
            let mut eol = pos;
            while eol < dlen && doc[eol] != b'\n' {
                eol += 1;
            }
            let llen = eol - pos;
            if in_code {
                if llen >= 3 && doc[pos] == b'`' && doc[pos + 1] == b'`' && doc[pos + 2] == b'`' {
                    out.extend_from_slice(b"</code></pre>\n");
                    in_code = false;
                } else {
                    for &x in &doc[pos..eol] {
                        emit_escaped(&mut out, x);
                    }
                    out.push(b'\n');
                }
            } else if llen == 0 {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
            } else if llen >= 3 && doc[pos] == b'`' && doc[pos + 1] == b'`' && doc[pos + 2] == b'`' {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
                out.extend_from_slice(b"<pre><code>");
                in_code = true;
            } else if llen == 3 && doc[pos] == b'-' && doc[pos + 1] == b'-' && doc[pos + 2] == b'-' {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
                out.extend_from_slice(b"<hr/>\n");
            } else if doc[pos] == b'#' {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
                let mut lvl = 0usize;
                while pos + lvl < eol && doc[pos + lvl] == b'#' && lvl < 6 {
                    lvl += 1;
                }
                let mut tbeg = pos + lvl;
                if tbeg < eol && doc[tbeg] == b' ' {
                    tbeg += 1;
                }
                out.extend_from_slice(b"<h");
                out.push(b'0' + lvl as u8);
                out.push(b'>');
                emit_inline(&doc, tbeg, eol, &mut out);
                out.extend_from_slice(b"</h");
                out.push(b'0' + lvl as u8);
                out.extend_from_slice(b">\n");
            } else if llen >= 2 && doc[pos] == b'>' && doc[pos + 1] == b' ' {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
                out.extend_from_slice(b"<blockquote>");
                emit_inline(&doc, pos + 2, eol, &mut out);
                out.extend_from_slice(b"</blockquote>\n");
            } else if llen >= 2 && doc[pos] == b'-' && doc[pos + 1] == b' ' {
                if !in_list {
                    out.extend_from_slice(b"<ul>\n");
                    in_list = true;
                }
                out.extend_from_slice(b"<li>");
                emit_inline(&doc, pos + 2, eol, &mut out);
                out.extend_from_slice(b"</li>\n");
            } else {
                if in_list {
                    out.extend_from_slice(b"</ul>\n");
                    in_list = false;
                }
                out.extend_from_slice(b"<p>");
                emit_inline(&doc, pos, eol, &mut out);
                out.extend_from_slice(b"</p>\n");
            }
            pos = if eol < dlen { eol + 1 } else { dlen };
        }
        if in_list { out.extend_from_slice(b"</ul>\n"); }
        if in_code { out.extend_from_slice(b"</code></pre>\n"); }
        let n = out.len();
        total_html += n as i64;
        let mut h = n as i64;
        for i in (0..n).step_by(8) {
            h = (h * 131 + out[i] as i64) % mod_v;
        }
        ck = (ck * 31 + h) % mod_v;
    }
    println!("{total_html}\n{ck}");
}
