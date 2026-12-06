struct Main {
    static func appendAscii(_ dst: inout [UInt8], _ s: String) {
        for b in s.utf8 { dst.append(b) }
    }

    static func emitEscaped(_ out: inout [UInt8], _ n: inout Int, _ b: UInt8) {
        if b == 38 {
            out[n] = 38; out[n+1] = 97; out[n+2] = 109; out[n+3] = 112; out[n+4] = 59; n += 5
        } else if b == 60 {
            out[n] = 38; out[n+1] = 108; out[n+2] = 116; out[n+3] = 59; n += 4
        } else if b == 62 {
            out[n] = 38; out[n+1] = 103; out[n+2] = 116; out[n+3] = 59; n += 4
        } else if b == 34 {
            out[n] = 38; out[n+1] = 113; out[n+2] = 117; out[n+3] = 111; out[n+4] = 116; out[n+5] = 59; n += 6
        } else {
            out[n] = b; n += 1
        }
    }

    static func emitTag(_ out: inout [UInt8], _ n: inout Int, _ tag: [UInt8]) {
        for b in tag { out[n] = b; n += 1 }
    }

    static func main() {
        let modV: Int64 = 1000000007
        let tHO = Array("<h".utf8), tHC = Array("</h".utf8)
        let tPO = Array("<p>".utf8), tPC = Array("</p>\n".utf8)
        let tPreO = Array("<pre><code>".utf8), tPreC = Array("</code></pre>\n".utf8)
        let tBqO = Array("<blockquote>".utf8), tBqC = Array("</blockquote>\n".utf8)
        let tUlO = Array("<ul>\n".utf8), tUlC = Array("</ul>\n".utf8)
        let tLiO = Array("<li>".utf8), tLiC = Array("</li>\n".utf8)
        let tHr = Array("<hr/>\n".utf8)
        let tEmO = Array("<em>".utf8), tEmC = Array("</em>".utf8)
        let tStO = Array("<strong>".utf8), tStC = Array("</strong>".utf8)
        let tCdO = Array("<code>".utf8), tCdC = Array("</code>".utf8)
        let tA1 = Array("<a href=\"".utf8), tA2 = Array("\">".utf8), tA3 = Array("</a>".utf8)

        let chunk = Array((
            "# Section Heading & Overview\n\n" +
            "This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n" +
            "> Quote with **strong** & \"escaped\" characters <tag>.\n\n" +
            "- First list item with `x < y`\n" +
            "- Second list item with *italic* and [link](https://example.com)\n" +
            "- Third item with normal prose & numbers 12345\n\n" +
            "---\n\n" +
            "```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n" +
            "## Subsection Details\n" +
            "Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n"
        ).utf8)

        var doc = [UInt8](); doc.reserveCapacity(32768)
        while doc.count < 32768 {
            let take = min(chunk.count, 32768 - doc.count)
            doc.append(contentsOf: chunk[0..<take])
        }
        let dlen = doc.count
        var out = [UInt8](repeating: 0, count: dlen * 3)

        func emitInline(_ beg: Int, _ endP: Int, _ n: inout Int) {
            var i = beg
            while i < endP {
                let b = doc[i]
                if b == 96 {
                    var j = i + 1
                    while j < endP && doc[j] != 96 { j += 1 }
                    if j < endP {
                        emitTag(&out, &n, tCdO)
                        for k in (i + 1)..<j { emitEscaped(&out, &n, doc[k]) }
                        emitTag(&out, &n, tCdC)
                        i = j + 1
                    } else { emitEscaped(&out, &n, b); i += 1 }
                } else if b == 42 && i + 1 < endP && doc[i + 1] == 42 {
                    var j = i + 2
                    while j + 1 < endP && !(doc[j] == 42 && doc[j + 1] == 42) { j += 1 }
                    if j + 1 < endP {
                        emitTag(&out, &n, tStO)
                        for k in (i + 2)..<j { emitEscaped(&out, &n, doc[k]) }
                        emitTag(&out, &n, tStC)
                        i = j + 2
                    } else { emitEscaped(&out, &n, b); i += 1 }
                } else if b == 42 {
                    var j = i + 1
                    while j < endP && doc[j] != 42 { j += 1 }
                    if j < endP {
                        emitTag(&out, &n, tEmO)
                        for k in (i + 1)..<j { emitEscaped(&out, &n, doc[k]) }
                        emitTag(&out, &n, tEmC)
                        i = j + 1
                    } else { emitEscaped(&out, &n, b); i += 1 }
                } else if b == 91 {
                    var rb = i + 1
                    while rb < endP && doc[rb] != 93 { rb += 1 }
                    if rb + 2 < endP && doc[rb + 1] == 40 {
                        var rp = rb + 2
                        while rp < endP && doc[rp] != 41 { rp += 1 }
                        if rp < endP {
                            emitTag(&out, &n, tA1)
                            for k in (rb + 2)..<rp { emitEscaped(&out, &n, doc[k]) }
                            emitTag(&out, &n, tA2)
                            for k in (i + 1)..<rb { emitEscaped(&out, &n, doc[k]) }
                            emitTag(&out, &n, tA3)
                            i = rp + 1
                        } else { emitEscaped(&out, &n, b); i += 1 }
                    } else { emitEscaped(&out, &n, b); i += 1 }
                } else { emitEscaped(&out, &n, b); i += 1 }
            }
        }

        var totalHTML: Int64 = 0, ck: Int64 = 0
        for _ in 0..<40 {
            var n = 0, pos = 0, inCode = false, inList = false
            while pos < dlen {
                var eol = pos
                while eol < dlen && doc[eol] != 10 { eol += 1 }
                let llen = eol - pos
                if inCode {
                    if llen >= 3 && doc[pos] == 96 && doc[pos + 1] == 96 && doc[pos + 2] == 96 {
                        emitTag(&out, &n, tPreC); inCode = false
                    } else {
                        for k in pos..<eol { emitEscaped(&out, &n, doc[k]) }
                        out[n] = 10; n += 1
                    }
                } else if llen == 0 {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                } else if llen >= 3 && doc[pos] == 96 && doc[pos + 1] == 96 && doc[pos + 2] == 96 {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                    emitTag(&out, &n, tPreO); inCode = true
                } else if llen == 3 && doc[pos] == 45 && doc[pos + 1] == 45 && doc[pos + 2] == 45 {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                    emitTag(&out, &n, tHr)
                } else if doc[pos] == 35 {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                    var lvl = 0
                    while pos + lvl < eol && doc[pos + lvl] == 35 && lvl < 6 { lvl += 1 }
                    var tbeg = pos + lvl
                    if tbeg < eol && doc[tbeg] == 32 { tbeg += 1 }
                    emitTag(&out, &n, tHO)
                    out[n] = UInt8(48 + lvl); out[n + 1] = 62; n += 2
                    emitInline(tbeg, eol, &n)
                    emitTag(&out, &n, tHC)
                    out[n] = UInt8(48 + lvl); out[n + 1] = 62; out[n + 2] = 10; n += 3
                } else if llen >= 2 && doc[pos] == 62 && doc[pos + 1] == 32 {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                    emitTag(&out, &n, tBqO)
                    emitInline(pos + 2, eol, &n)
                    emitTag(&out, &n, tBqC)
                } else if llen >= 2 && doc[pos] == 45 && doc[pos + 1] == 32 {
                    if !inList { emitTag(&out, &n, tUlO); inList = true }
                    emitTag(&out, &n, tLiO)
                    emitInline(pos + 2, eol, &n)
                    emitTag(&out, &n, tLiC)
                } else {
                    if inList { emitTag(&out, &n, tUlC); inList = false }
                    emitTag(&out, &n, tPO)
                    emitInline(pos, eol, &n)
                    emitTag(&out, &n, tPC)
                }
                pos = (eol < dlen) ? eol + 1 : dlen
            }
            if inList { emitTag(&out, &n, tUlC) }
            if inCode { emitTag(&out, &n, tPreC) }
            totalHTML += Int64(n)
            var h = Int64(n)
            var i = 0
            while i < n {
                h = (h * 131 + Int64(out[i])) % modV
                i += 8
            }
            ck = (ck * 31 + h) % modV
        }
        print(totalHTML)
        print(ck)
    }
}
Main.main()
