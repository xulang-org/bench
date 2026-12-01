#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    pcre2_code *code;
    int has_jit;
} CompiledRe;

static CompiledRe compile_re(const char *pat, uint32_t opts) {
    int errcode = 0;
    PCRE2_SIZE erroff = 0;
    pcre2_code *re = pcre2_compile((PCRE2_SPTR)pat, PCRE2_ZERO_TERMINATED, opts, &errcode, &erroff, NULL);
    if (!re) {
        fprintf(stderr, "pcre2_compile failed (%s): %d\n", pat, errcode);
        exit(1);
    }
    int has_jit = (pcre2_jit_compile(re, PCRE2_JIT_COMPLETE) == 0);
    return (CompiledRe){re, has_jit};
}

static inline int match_re(CompiledRe re, const char *s, size_t len, size_t off, pcre2_match_data *md) {
    if (re.has_jit) {
        return pcre2_jit_match(re.code, (PCRE2_SPTR)s, len, off, 0, md, NULL);
    }
    return pcre2_match(re.code, (PCRE2_SPTR)s, len, off, 0, md, NULL);
}

static char *build_text_b(int64_t rows, size_t *out_len) {
    static const char *methods[4] = {"GET", "POST", "PUT", "DELETE"};
    size_t cap = (size_t)rows * 96 + 64;
    char *buf = (char *)malloc(cap);
    if (!buf) exit(1);
    size_t pos = 0;
    int64_t i = 0;
    while (i < rows) {
        int sec = (int)(i % 60);
        int r9 = (int)(i % 9);
        int n = 0;
        if ((i % 90) == 15) {
            n = snprintf(buf + pos, cap - pos,
                         "2026-12-01T12:00:%02dZ WARN worker=%lld msg=ERROR_TIMEOUT elapsed=5000ms status=504\n",
                         sec, (long long)i);
        } else if ((i % 18) == 3) {
            n = snprintf(buf + pos, cap - pos,
                         "2026-12-01T12:00:%02dZ ERR worker=%lld code=ERROR_CONN:%lld host=srv%lld\n",
                         sec, (long long)i, (long long)(1000 + i), (long long)(i % 7));
        } else if (r9 == 1 || r9 == 2 || r9 == 4 || r9 == 7) {
            n = snprintf(buf + pos, cap - pos,
                         "2026-12-01T12:00:%02dZ INFO method=%s path=/api/v1/items/%lld ok latency=12ms\n",
                         sec, methods[i % 4], (long long)i);
        } else {
            n = snprintf(buf + pos, cap - pos,
                         "2026-12-01T12:00:%02dZ DBG heartbeat tick=%lld pool=default queue_depth=%lld\n",
                         sec, (long long)i, (long long)(i % 16));
        }
        if (n < 0) exit(1);
        pos += (size_t)n;
        i += 1;
    }
    *out_len = pos;
    return buf;
}

static char *build_text_c(size_t *out_len) {
    size_t cap = 32768;
    char *buf = (char *)malloc(cap);
    if (!buf) exit(1);
    size_t pos = 0;
    int64_t i = 0;
    while (i < 200) {
        int n = snprintf(buf + pos, cap - pos,
                         "TS=2026-12-%02lld %02lld:%02lld:%02lld TOK=abcdefgh%lld ID=%lld\n",
                         (long long)((i % 28) + 1), (long long)(i % 24),
                         (long long)((i * 3) % 60), (long long)((i * 7) % 60),
                         (long long)(1000 + i), (long long)(i % 97));
        if (n < 0) exit(1);
        pos += (size_t)n;
        i += 1;
    }
    i = 0;
    while (i < 400) {
        int n = snprintf(buf + pos, cap - pos,
                         "PAD_ROW_%04lld CPU=%lld%% MEM=%lldMB OK\n",
                         (long long)i, (long long)(i % 100), (long long)(128 + (i % 512)));
        if (n < 0) exit(1);
        pos += (size_t)n;
        i += 1;
    }
    *out_len = pos;
    return buf;
}

static char *build_text_d(size_t *out_len) {
    /* "log: foo_ERROR item=12 bar_error MIX_Error; 中文测试正则表达式 性能基准与正确性验证;\n" */
    static const char chunk[] =
        "log: foo_ERROR item=12 bar_error MIX_Error; "
        "\xe4\xb8\xad\xe6\x96\x87\xe6\xb5\x8b\xe8\xaf\x95\xe6\xad\xa3\xe5\x88\x99\xe8\xa1\xa8\xe8\xbe\xbe\xe5\xbc\x8f "
        "\xe6\x80\xa7\xe8\x83\xbd\xe5\x9f\xba\xe5\x87\x86\xe4\xb8\x8e\xe6\xad\xa3\xe7\xa1\xae\xe6\x80\xa7\xe9\xaa\x8c\xe8\xaf\x81;\n";
    size_t clen = sizeof(chunk) - 1;
    size_t cap = clen * 65 + 1;
    char *buf = (char *)malloc(cap);
    if (!buf) exit(1);
    int64_t i = 0;
    while (i < 65) {
        memcpy(buf + (size_t)i * clen, chunk, clen);
        i += 1;
    }
    buf[clen * 65] = '\0';
    *out_len = clen * 65;
    return buf;
}

static void run_idx(CompiledRe re, pcre2_match_data *md, const char *s, size_t len,
                    int64_t iters, int64_t *match_count, int64_t *byte_sum) {
    int64_t i = 0;
    while (i < iters) {
        size_t pos = 0;
        while (pos <= len) {
            int rc = match_re(re, s, len, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE *ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            *match_count += 1;
            *byte_sum += (int64_t)(me - ms);
            pos = (me > ms) ? me : ms + 1;
        }
        i += 1;
    }
}

static void run_sub(CompiledRe re, pcre2_match_data *md, const char *s, size_t len,
                    int64_t iters, int ngroups, int64_t *match_count, int64_t *byte_sum) {
    int64_t i = 0;
    while (i < iters) {
        size_t pos = 0;
        while (pos <= len) {
            int rc = match_re(re, s, len, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE *ov = pcre2_get_ovector_pointer(md);
            *match_count += 1;
            int k = 0;
            while (k <= ngroups) {
                if (ov[2 * k] != PCRE2_UNSET) {
                    *byte_sum += (int64_t)(ov[2 * k + 1] - ov[2 * k]);
                }
                k += 1;
            }
            pos = (ov[1] > ov[0]) ? ov[1] : ov[0] + 1;
        }
        i += 1;
    }
}

int main(void) {
    CompiledRe re_lit = compile_re("ERROR_TIMEOUT", 0);
    CompiledRe re_pfx = compile_re("ERROR_[A-Z]+:[0-9]+", 0);
    CompiledRe re_alt = compile_re("GET|POST|PUT|DELETE", 0);
    CompiledRe re_ts = compile_re("([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})", 0);
    CompiledRe re_amb = compile_re("([a-z]+)([a-z]+[0-9]+)", 0);
    CompiledRe re_han = compile_re("\\p{Han}+", PCRE2_UTF | PCRE2_UCP);
    CompiledRe re_icase = compile_re("(?i)[a-z]+_error", PCRE2_UTF | PCRE2_UCP);
    pcre2_match_data *md = pcre2_match_data_create(16, NULL);

    size_t len_b = 0, len_c = 0, len_d = 0;
    char *text_b = build_text_b(1800, &len_b);
    char *text_c = build_text_c(&len_c);
    char *text_d = build_text_d(&len_d);

    int64_t match_count = 0;
    int64_t byte_sum = 0;

    run_idx(re_lit, md, text_b, len_b, 150, &match_count, &byte_sum);
    run_idx(re_pfx, md, text_b, len_b, 150, &match_count, &byte_sum);
    run_idx(re_alt, md, text_b, len_b, 80, &match_count, &byte_sum);
    run_sub(re_ts, md, text_c, len_c, 80, 6, &match_count, &byte_sum);
    run_sub(re_amb, md, text_c, len_c, 80, 2, &match_count, &byte_sum);
    run_idx(re_han, md, text_d, len_d, 80, &match_count, &byte_sum);
    run_idx(re_icase, md, text_d, len_d, 80, &match_count, &byte_sum);

    printf("%lld\n%lld\n", (long long)match_count, (long long)byte_sum);

    free(text_b);
    free(text_c);
    free(text_d);
    pcre2_match_data_free(md);
    pcre2_code_free(re_lit.code);
    pcre2_code_free(re_pfx.code);
    pcre2_code_free(re_alt.code);
    pcre2_code_free(re_ts.code);
    pcre2_code_free(re_amb.code);
    pcre2_code_free(re_han.code);
    pcre2_code_free(re_icase.code);
    return 0;
}
