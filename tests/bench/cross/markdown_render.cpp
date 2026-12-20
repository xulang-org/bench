#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string_view>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int DLEN = 32768;

inline void emit_str(std::vector<uint8_t>& out, int& n, std::string_view s) {
    std::memcpy(out.data() + n, s.data(), s.size());
    n += static_cast<int>(s.size());
}

inline void emit_escaped(std::vector<uint8_t>& out, int& n, uint8_t b) {
    if (b == '&') emit_str(out, n, "&amp;");
    else if (b == '<') emit_str(out, n, "&lt;");
    else if (b == '>') emit_str(out, n, "&gt;");
    else if (b == '"') emit_str(out, n, "&quot;");
    else out[static_cast<size_t>(n++)] = b;
}

void emit_inline(const std::vector<uint8_t>& src, int beg, int end_p,
                 std::vector<uint8_t>& out, int& n) {
    int i = beg;
    while (i < end_p) {
        uint8_t b = src[static_cast<size_t>(i)];
        if (b == '`') {
            int j = i + 1;
            while (j < end_p && src[static_cast<size_t>(j)] != '`') ++j;
            if (j < end_p) {
                emit_str(out, n, "<code>");
                for (int k = i + 1; k < j; ++k) emit_escaped(out, n, src[static_cast<size_t>(k)]);
                emit_str(out, n, "</code>");
                i = j + 1;
            } else {
                emit_escaped(out, n, b);
                ++i;
            }
        } else if (b == '*' && i + 1 < end_p && src[static_cast<size_t>(i + 1)] == '*') {
            int j = i + 2;
            while (j + 1 < end_p &&
                   !(src[static_cast<size_t>(j)] == '*' && src[static_cast<size_t>(j + 1)] == '*')) {
                ++j;
            }
            if (j + 1 < end_p) {
                emit_str(out, n, "<strong>");
                for (int k = i + 2; k < j; ++k) emit_escaped(out, n, src[static_cast<size_t>(k)]);
                emit_str(out, n, "</strong>");
                i = j + 2;
            } else {
                emit_escaped(out, n, b);
                ++i;
            }
        } else if (b == '*') {
            int j = i + 1;
            while (j < end_p && src[static_cast<size_t>(j)] != '*') ++j;
            if (j < end_p) {
                emit_str(out, n, "<em>");
                for (int k = i + 1; k < j; ++k) emit_escaped(out, n, src[static_cast<size_t>(k)]);
                emit_str(out, n, "</em>");
                i = j + 1;
            } else {
                emit_escaped(out, n, b);
                ++i;
            }
        } else if (b == '[') {
            int rb = i + 1;
            while (rb < end_p && src[static_cast<size_t>(rb)] != ']') ++rb;
            if (rb + 2 < end_p && src[static_cast<size_t>(rb + 1)] == '(') {
                int rp = rb + 2;
                while (rp < end_p && src[static_cast<size_t>(rp)] != ')') ++rp;
                if (rp < end_p) {
                    emit_str(out, n, "<a href=\"");
                    for (int k = rb + 2; k < rp; ++k) emit_escaped(out, n, src[static_cast<size_t>(k)]);
                    emit_str(out, n, "\">");
                    for (int k = i + 1; k < rb; ++k) emit_escaped(out, n, src[static_cast<size_t>(k)]);
                    emit_str(out, n, "</a>");
                    i = rp + 1;
                } else {
                    emit_escaped(out, n, b);
                    ++i;
                }
            } else {
                emit_escaped(out, n, b);
                ++i;
            }
        } else {
            emit_escaped(out, n, b);
            ++i;
        }
    }
}

}  // namespace

int main() {
    constexpr std::string_view chunk =
        "# Section Heading & Overview\n\n"
        "This paragraph has **bold text**, *italic emphasis*, `inline_code <T>`, and [docs](https://xulang.org/docs?a=1&b=2).\n"
        "> Quote with **strong** & \"escaped\" characters <tag>.\n\n"
        "- First list item with `x < y`\n"
        "- Second list item with *italic* and [link](https://example.com)\n"
        "- Third item with normal prose & numbers 12345\n\n"
        "---\n\n"
        "```\nfn sample(x int) int {\n    if x < 10 && x > 0 { << x * 2 }\n    << 0\n}\n```\n\n"
        "## Subsection Details\n"
        "Another line with *multiple* **inline** `tokens` & symbols <>\".\n\n";

    const int clen = static_cast<int>(chunk.size());
    std::vector<uint8_t> doc(DLEN);
    std::vector<uint8_t> out(DLEN * 3);

    int filled = 0;
    while (filled < DLEN) {
        int take = std::min(DLEN - filled, clen);
        std::memcpy(doc.data() + filled, chunk.data(), static_cast<size_t>(take));
        filled += take;
    }

    int64_t total_html = 0;
    int64_t ck = 0;
    for (int pass = 0; pass < 40; ++pass) {
        int n = 0;
        int pos = 0;
        bool in_code = false;
        bool in_list = false;
        while (pos < DLEN) {
            int eol = pos;
            while (eol < DLEN && doc[static_cast<size_t>(eol)] != '\n') ++eol;
            int llen = eol - pos;
            auto upos = static_cast<size_t>(pos);
            if (in_code) {
                if (llen >= 3 && doc[upos] == '`' && doc[upos + 1] == '`' && doc[upos + 2] == '`') {
                    emit_str(out, n, "</code></pre>\n");
                    in_code = false;
                } else {
                    for (int k = pos; k < eol; ++k) emit_escaped(out, n, doc[static_cast<size_t>(k)]);
                    out[static_cast<size_t>(n++)] = '\n';
                }
            } else if (llen == 0) {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
            } else if (llen >= 3 && doc[upos] == '`' && doc[upos + 1] == '`' && doc[upos + 2] == '`') {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
                emit_str(out, n, "<pre><code>");
                in_code = true;
            } else if (llen == 3 && doc[upos] == '-' && doc[upos + 1] == '-' && doc[upos + 2] == '-') {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
                emit_str(out, n, "<hr/>\n");
            } else if (doc[upos] == '#') {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
                int lvl = 0;
                while (pos + lvl < eol && doc[static_cast<size_t>(pos + lvl)] == '#' && lvl < 6) ++lvl;
                int tbeg = pos + lvl;
                if (tbeg < eol && doc[static_cast<size_t>(tbeg)] == ' ') ++tbeg;
                emit_str(out, n, "<h");
                out[static_cast<size_t>(n++)] = static_cast<uint8_t>('0' + lvl);
                out[static_cast<size_t>(n++)] = '>';
                emit_inline(doc, tbeg, eol, out, n);
                emit_str(out, n, "</h");
                out[static_cast<size_t>(n++)] = static_cast<uint8_t>('0' + lvl);
                out[static_cast<size_t>(n++)] = '>';
                out[static_cast<size_t>(n++)] = '\n';
            } else if (llen >= 2 && doc[upos] == '>' && doc[upos + 1] == ' ') {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
                emit_str(out, n, "<blockquote>");
                emit_inline(doc, pos + 2, eol, out, n);
                emit_str(out, n, "</blockquote>\n");
            } else if (llen >= 2 && doc[upos] == '-' && doc[upos + 1] == ' ') {
                if (!in_list) {
                    emit_str(out, n, "<ul>\n");
                    in_list = true;
                }
                emit_str(out, n, "<li>");
                emit_inline(doc, pos + 2, eol, out, n);
                emit_str(out, n, "</li>\n");
            } else {
                if (in_list) {
                    emit_str(out, n, "</ul>\n");
                    in_list = false;
                }
                emit_str(out, n, "<p>");
                emit_inline(doc, pos, eol, out, n);
                emit_str(out, n, "</p>\n");
            }
            pos = (eol < DLEN) ? eol + 1 : DLEN;
        }
        if (in_list) emit_str(out, n, "</ul>\n");
        if (in_code) emit_str(out, n, "</code></pre>\n");
        total_html += n;
        int64_t h = n;
        for (int i = 0; i < n; i += 8) {
            h = (h * 131 + out[static_cast<size_t>(i)]) % MOD_V;
        }
        ck = (ck * 31 + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_html),
                static_cast<long long>(ck));
    return 0;
}
