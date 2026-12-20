package main

import "fmt"

func emitEscaped(out []byte, n int, b byte) int {
	switch b {
	case '&':
		copy(out[n:], "&amp;")
		return n + 5
	case '<':
		copy(out[n:], "&lt;")
		return n + 4
	case '>':
		copy(out[n:], "&gt;")
		return n + 4
	case '"':
		copy(out[n:], "&quot;")
		return n + 6
	default:
		out[n] = b
		return n + 1
	}
}

func emitInline(src []byte, beg, endP int, out []byte, n int) int {
	i := beg
	for i < endP {
		b := src[i]
		if b == '`' {
			j := i + 1
			for j < endP && src[j] != '`' {
				j++
			}
			if j < endP {
				copy(out[n:], "<code>"); n += 6
				for k := i + 1; k < j; k++ { n = emitEscaped(out, n, src[k]) }
				copy(out[n:], "</code>"); n += 7
				i = j + 1
			} else {
				n = emitEscaped(out, n, b); i++
			}
		} else if b == '*' && i+1 < endP && src[i+1] == '*' {
			j := i + 2
			for j+1 < endP && !(src[j] == '*' && src[j+1] == '*') {
				j++
			}
			if j+1 < endP {
				copy(out[n:], "<strong>"); n += 8
				for k := i + 2; k < j; k++ { n = emitEscaped(out, n, src[k]) }
				copy(out[n:], "</strong>"); n += 9
				i = j + 2
			} else {
				n = emitEscaped(out, n, b); i++
			}
		} else if b == '*' {
			j := i + 1
			for j < endP && src[j] != '*' {
				j++
			}
			if j < endP {
				copy(out[n:], "<em>"); n += 4
				for k := i + 1; k < j; k++ { n = emitEscaped(out, n, src[k]) }
				copy(out[n:], "</em>"); n += 5
				i = j + 1
			} else {
				n = emitEscaped(out, n, b); i++
			}
		} else if b == '[' {
			rb := i + 1
			for rb < endP && src[rb] != ']' {
				rb++
			}
			if rb+2 < endP && src[rb+1] == '(' {
				rp := rb + 2
				for rp < endP && src[rp] != ')' {
					rp++
				}
				if rp < endP {
					copy(out[n:], `<a href="`); n += 9
					for k := rb + 2; k < rp; k++ { n = emitEscaped(out, n, src[k]) }
					copy(out[n:], `">`); n += 2
					for k := i + 1; k < rb; k++ { n = emitEscaped(out, n, src[k]) }
					copy(out[n:], "</a>"); n += 4
					i = rp + 1
				} else {
					n = emitEscaped(out, n, b); i++
				}
			} else {
				n = emitEscaped(out, n, b); i++
			}
		} else {
			n = emitEscaped(out, n, b); i++
		}
	}
	return n
}

func main() {
	const modV int64 = 1000000007
	chunk := "# Section Heading & Overview\n\n" +
		"This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n" +
		"> Quote with **strong** & \"escaped\" characters <tag>.\n\n" +
		"- First list item with `x < y`\n" +
		"- Second list item with *italic* and [link](https://example.com)\n" +
		"- Third item with normal prose & numbers 12345\n\n" +
		"---\n\n" +
		"```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n" +
		"## Subsection Details\n" +
		"Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n"

	doc := make([]byte, 0, 32768)
	for len(doc) < 32768 {
		rem := 32768 - len(doc)
		if rem > len(chunk) { rem = len(chunk) }
		doc = append(doc, chunk[:rem]...)
	}
	dlen := len(doc)
	out := make([]byte, dlen*3)
	var totalHTML, ck int64

	for pass := 0; pass < 40; pass++ {
		n := 0
		pos, inCode, inList := 0, 0, 0
		for pos < dlen {
			eol := pos
			for eol < dlen && doc[eol] != '\n' { eol++ }
			llen := eol - pos
			if inCode == 1 {
				if llen >= 3 && doc[pos] == '`' && doc[pos+1] == '`' && doc[pos+2] == '`' {
					copy(out[n:], "</code></pre>\n"); n += 14
					inCode = 0
				} else {
					for k := pos; k < eol; k++ { n = emitEscaped(out, n, doc[k]) }
					out[n] = '\n'; n++
				}
			} else if llen == 0 {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
			} else if llen >= 3 && doc[pos] == '`' && doc[pos+1] == '`' && doc[pos+2] == '`' {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
				copy(out[n:], "<pre><code>"); n += 11
				inCode = 1
			} else if llen == 3 && doc[pos] == '-' && doc[pos+1] == '-' && doc[pos+2] == '-' {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
				copy(out[n:], "<hr/>\n"); n += 6
			} else if doc[pos] == '#' {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
				lvl := 0
				for pos+lvl < eol && doc[pos+lvl] == '#' && lvl < 6 { lvl++ }
				tbeg := pos + lvl
				if tbeg < eol && doc[tbeg] == ' ' { tbeg++ }
				copy(out[n:], "<h"); out[n+2] = byte('0' + lvl); out[n+3] = '>'; n += 4
				n = emitInline(doc, tbeg, eol, out, n)
				copy(out[n:], "</h"); out[n+3] = byte('0' + lvl); out[n+4] = '>'; out[n+5] = '\n'; n += 6
			} else if llen >= 2 && doc[pos] == '>' && doc[pos+1] == ' ' {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
				copy(out[n:], "<blockquote>"); n += 12
				n = emitInline(doc, pos+2, eol, out, n)
				copy(out[n:], "</blockquote>\n"); n += 14
			} else if llen >= 2 && doc[pos] == '-' && doc[pos+1] == ' ' {
				if inList == 0 { copy(out[n:], "<ul>\n"); n += 5; inList = 1 }
				copy(out[n:], "<li>"); n += 4
				n = emitInline(doc, pos+2, eol, out, n)
				copy(out[n:], "</li>\n"); n += 6
			} else {
				if inList == 1 { copy(out[n:], "</ul>\n"); n += 6; inList = 0 }
				copy(out[n:], "<p>"); n += 3
				n = emitInline(doc, pos, eol, out, n)
				copy(out[n:], "</p>\n"); n += 5
			}
			if eol < dlen { pos = eol + 1 } else { pos = dlen }
		}
		if inList == 1 { copy(out[n:], "</ul>\n"); n += 6 }
		if inCode == 1 { copy(out[n:], "</code></pre>\n"); n += 14 }
		totalHTML += int64(n)
		h := int64(n)
		for i := 0; i < n; i += 8 {
			h = (h*131 + int64(out[i])) % modV
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Println(totalHTML)
	fmt.Println(ck)
}
