#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static inline void emit_str(uint8_t *out, int *n, const char *s, int len) {
    memcpy(out + *n, s, (size_t)len);
    *n += len;
}

static inline void emit_escaped(uint8_t *out, int *n, uint8_t b) {
    if (b == '&') emit_str(out, n, "&amp;", 5);
    else if (b == '<') emit_str(out, n, "&lt;", 4);
    else if (b == '>') emit_str(out, n, "&gt;", 4);
    else if (b == '"') emit_str(out, n, "&quot;", 6);
    else out[(*n)++] = b;
}

static void emit_inline(const uint8_t *src, int beg, int end_p, uint8_t *out, int *n) {
    int i = beg;
    while (i < end_p) {
        uint8_t b = src[i];
        if (b == '`') {
            int j = i + 1;
            while (j < end_p && src[j] != '`') j++;
            if (j < end_p) {
                emit_str(out, n, "<code>", 6);
                for (int k = i + 1; k < j; k++) emit_escaped(out, n, src[k]);
                emit_str(out, n, "</code>", 7);
                i = j + 1;
            } else { emit_escaped(out, n, b); i++; }
        } else if (b == '*' && i + 1 < end_p && src[i + 1] == '*') {
            int j = i + 2;
            while (j + 1 < end_p && !(src[j] == '*' && src[j + 1] == '*')) j++;
            if (j + 1 < end_p) {
                emit_str(out, n, "<strong>", 8);
                for (int k = i + 2; k < j; k++) emit_escaped(out, n, src[k]);
                emit_str(out, n, "</strong>", 9);
                i = j + 2;
            } else { emit_escaped(out, n, b); i++; }
        } else if (b == '*') {
            int j = i + 1;
            while (j < end_p && src[j] != '*') j++;
            if (j < end_p) {
                emit_str(out, n, "<em>", 4);
                for (int k = i + 1; k < j; k++) emit_escaped(out, n, src[k]);
                emit_str(out, n, "</em>", 5);
                i = j + 1;
            } else { emit_escaped(out, n, b); i++; }
        } else if (b == '[') {
            int rb = i + 1;
            while (rb < end_p && src[rb] != ']') rb++;
            if (rb + 2 < end_p && src[rb + 1] == '(') {
                int rp = rb + 2;
                while (rp < end_p && src[rp] != ')') rp++;
                if (rp < end_p) {
                    emit_str(out, n, "<a href=\"", 9);
                    for (int k = rb + 2; k < rp; k++) emit_escaped(out, n, src[k]);
                    emit_str(out, n, "\">", 2);
                    for (int k = i + 1; k < rb; k++) emit_escaped(out, n, src[k]);
                    emit_str(out, n, "</a>", 4);
                    i = rp + 1;
                } else { emit_escaped(out, n, b); i++; }
            } else { emit_escaped(out, n, b); i++; }
        } else {
            emit_escaped(out, n, b);
            i++;
        }
    }
}

int main(void) {
    const int64_t mod_v = 1000000007;
    const char *chunk =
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
    int clen = (int)strlen(chunk);
    const int dlen = 32768;
    uint8_t *doc = (uint8_t *)malloc((size_t)dlen);
    uint8_t *out = (uint8_t *)malloc((size_t)(dlen * 3));
    int filled = 0;
    while (filled < dlen) {
        int take = dlen - filled;
        if (take > clen) take = clen;
        memcpy(doc + filled, chunk, (size_t)take);
        filled += take;
    }

    int64_t total_html = 0, ck = 0;
    for (int pass = 0; pass < 40; pass++) {
        int n = 0, pos = 0, in_code = 0, in_list = 0;
        while (pos < dlen) {
            int eol = pos;
            while (eol < dlen && doc[eol] != '\n') eol++;
            int llen = eol - pos;
            if (in_code) {
                if (llen >= 3 && doc[pos] == '`' && doc[pos + 1] == '`' && doc[pos + 2] == '`') {
                    emit_str(out, &n, "</code></pre>\n", 14);
                    in_code = 0;
                } else {
                    for (int k = pos; k < eol; k++) emit_escaped(out, &n, doc[k]);
                    out[n++] = '\n';
                }
            } else if (llen == 0) {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
            } else if (llen >= 3 && doc[pos] == '`' && doc[pos + 1] == '`' && doc[pos + 2] == '`') {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
                emit_str(out, &n, "<pre><code>", 11);
                in_code = 1;
            } else if (llen == 3 && doc[pos] == '-' && doc[pos + 1] == '-' && doc[pos + 2] == '-') {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
                emit_str(out, &n, "<hr/>\n", 6);
            } else if (doc[pos] == '#') {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
                int lvl = 0;
                while (pos + lvl < eol && doc[pos + lvl] == '#' && lvl < 6) lvl++;
                int tbeg = pos + lvl;
                if (tbeg < eol && doc[tbeg] == ' ') tbeg++;
                emit_str(out, &n, "<h", 2);
                out[n++] = (uint8_t)('0' + lvl);
                out[n++] = '>';
                emit_inline(doc, tbeg, eol, out, &n);
                emit_str(out, &n, "</h", 3);
                out[n++] = (uint8_t)('0' + lvl);
                out[n++] = '>';
                out[n++] = '\n';
            } else if (llen >= 2 && doc[pos] == '>' && doc[pos + 1] == ' ') {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
                emit_str(out, &n, "<blockquote>", 12);
                emit_inline(doc, pos + 2, eol, out, &n);
                emit_str(out, &n, "</blockquote>\n", 14);
            } else if (llen >= 2 && doc[pos] == '-' && doc[pos + 1] == ' ') {
                if (!in_list) { emit_str(out, &n, "<ul>\n", 5); in_list = 1; }
                emit_str(out, &n, "<li>", 4);
                emit_inline(doc, pos + 2, eol, out, &n);
                emit_str(out, &n, "</li>\n", 6);
            } else {
                if (in_list) { emit_str(out, &n, "</ul>\n", 6); in_list = 0; }
                emit_str(out, &n, "<p>", 3);
                emit_inline(doc, pos, eol, out, &n);
                emit_str(out, &n, "</p>\n", 5);
            }
            pos = (eol < dlen) ? eol + 1 : dlen;
        }
        if (in_list) emit_str(out, &n, "</ul>\n", 6);
        if (in_code) emit_str(out, &n, "</code></pre>\n", 14);
        total_html += n;
        int64_t h = n;
        for (int i = 0; i < n; i += 8) h = (h * 131 + out[i]) % mod_v;
        ck = (ck * 31 + h) % mod_v;
    }
    printf("%" PRId64 "\n%" PRId64 "\n", total_html, ck);
    free(doc); free(out);
    return 0;
}
