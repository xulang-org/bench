#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    const char *ptr;
    size_t len;
} Slice;

static char *build_text(int64_t rows, size_t *out_len) {
    size_t cap = (size_t)rows * 80 + 16;
    char *buf = (char *)malloc(cap);
    if (!buf) exit(1);
    size_t pos = 0;
    int64_t i = 0;
    while (i < rows) {
        int n = snprintf(
            buf + pos, cap - pos,
            "node_id=%lld, region=us_east_%lld; ver=%lld.%lld | tags=alpha,beta,gamma\n",
            (long long)(i + 100), (long long)((i % 9) + 1),
            (long long)((i % 9) + 1), (long long)((i * 7 + 3) % 99));
        if (n < 0) exit(1);
        pos += (size_t)n;
        i += 1;
    }
    *out_len = pos;
    return buf;
}

typedef struct {
    pcre2_code *code;
    int has_jit;
} CompiledRe;

static CompiledRe compile_re(const char *pat) {
    int errcode = 0;
    PCRE2_SIZE erroff = 0;
    pcre2_code *re = pcre2_compile((PCRE2_SPTR)pat, PCRE2_ZERO_TERMINATED, 0, &errcode, &erroff, NULL);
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

int main(void) {
    CompiledRe re_kv = compile_re("[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+");
    CompiledRe re_sep = compile_re("[,;| \n]+");
    CompiledRe re_ver = compile_re("([0-9]+)\\.([0-9]+)");
    pcre2_match_data *md = pcre2_match_data_create(16, NULL);

    size_t len_text = 0;
    char *text = build_text(36, &len_text);

    size_t vec_cap = 256;
    Slice *slices = (Slice *)malloc(vec_cap * sizeof(Slice));
    size_t sub_cap = len_text * 2 + 256;
    char *buf1 = (char *)malloc(sub_cap);
    char *buf2 = (char *)malloc(sub_cap);
    if (!slices || !buf1 || !buf2) exit(1);

    int64_t count = 0;
    int64_t checksum = 0;
    int64_t i = 0;
    while (i < 1200) {
        size_t pos = 0;
        size_t mcnt = 0;
        while (pos <= len_text) {
            int rc = match_re(re_kv, text, len_text, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE *ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            if (mcnt == vec_cap) {
                vec_cap *= 2;
                slices = (Slice *)realloc(slices, vec_cap * sizeof(Slice));
                if (!slices) exit(1);
            }
            slices[mcnt++] = (Slice){text + ms, me - ms};
            pos = (me > ms) ? me : ms + 1;
        }
        count += (int64_t)mcnt;
        checksum += (int64_t)mcnt;
        if (mcnt > 0) {
            checksum += (int64_t)(slices[0].len + slices[mcnt - 1].len);
        }

        pos = 0;
        size_t last = 0;
        size_t pcnt = 0;
        while (pos <= len_text) {
            int rc = match_re(re_sep, text, len_text, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE *ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            if (pcnt == vec_cap) {
                vec_cap *= 2;
                slices = (Slice *)realloc(slices, vec_cap * sizeof(Slice));
                if (!slices) exit(1);
            }
            slices[pcnt++] = (Slice){text + last, ms - last};
            last = me;
            pos = (me > ms) ? me : ms + 1;
        }
        if (pcnt == vec_cap) {
            vec_cap *= 2;
            slices = (Slice *)realloc(slices, vec_cap * sizeof(Slice));
            if (!slices) exit(1);
        }
        slices[pcnt++] = (Slice){text + last, len_text - last};
        count += (int64_t)pcnt;
        checksum += (int64_t)pcnt;
        if (pcnt > 0) {
            checksum += (int64_t)slices[0].len;
        }

        PCRE2_SIZE olen1 = sub_cap;
        uint32_t sopts1 = PCRE2_SUBSTITUTE_GLOBAL | PCRE2_SUBSTITUTE_EXTENDED |
                          (re_ver.has_jit ? 0u : PCRE2_NO_JIT);
        int rc1 = pcre2_substitute(re_ver.code, (PCRE2_SPTR)text, len_text, 0, sopts1, NULL, NULL,
                                   (PCRE2_SPTR)"v$1:$2", 6, (PCRE2_UCHAR *)buf1, &olen1);
        if (rc1 < 0) exit(1);

        PCRE2_SIZE olen2 = sub_cap;
        uint32_t sopts2 = PCRE2_SUBSTITUTE_GLOBAL | (re_kv.has_jit ? 0u : PCRE2_NO_JIT);
        int rc2 = pcre2_substitute(re_kv.code, (PCRE2_SPTR)buf1, olen1, 0, sopts2, NULL, NULL,
                                   (PCRE2_SPTR)"KEY=0", 5, (PCRE2_UCHAR *)buf2, &olen2);
        if (rc2 < 0) exit(1);

        checksum += (int64_t)(olen1 + olen2);
        if (olen2 > 0) {
            checksum += (int64_t)(unsigned char)buf2[0] + (int64_t)(unsigned char)buf2[olen2 - 1];
        }
        i += 1;
    }

    printf("%lld\n%lld\n", (long long)count, (long long)checksum);

    free(slices);
    free(buf1);
    free(buf2);
    free(text);
    pcre2_match_data_free(md);
    pcre2_code_free(re_kv.code);
    pcre2_code_free(re_sep.code);
    pcre2_code_free(re_ver.code);
    return 0;
}
