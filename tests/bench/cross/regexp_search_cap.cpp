#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <string_view>

namespace {

struct CompiledRe {
    pcre2_code* code = nullptr;
    bool has_jit = false;

    CompiledRe(const char* pat, uint32_t opts) {
        int errcode = 0;
        PCRE2_SIZE erroff = 0;
        code = pcre2_compile(reinterpret_cast<PCRE2_SPTR>(pat),
                             PCRE2_ZERO_TERMINATED, opts, &errcode, &erroff, nullptr);
        if (!code) {
            std::fprintf(stderr, "pcre2_compile failed (%s): %d\n", pat, errcode);
            std::exit(1);
        }
        has_jit = (pcre2_jit_compile(code, PCRE2_JIT_COMPLETE) == 0);
    }

    ~CompiledRe() {
        if (code) {
            pcre2_code_free(code);
        }
    }

    CompiledRe(const CompiledRe&) = delete;
    CompiledRe& operator=(const CompiledRe&) = delete;

    int match(std::string_view s, size_t off, pcre2_match_data* md) const {
        if (has_jit) {
            return pcre2_jit_match(code, reinterpret_cast<PCRE2_SPTR>(s.data()),
                                   s.size(), off, 0, md, nullptr);
        }
        return pcre2_match(code, reinterpret_cast<PCRE2_SPTR>(s.data()),
                           s.size(), off, 0, md, nullptr);
    }
};

struct MatchData {
    pcre2_match_data* md = nullptr;
    explicit MatchData(uint32_t ovecsize) : md(pcre2_match_data_create(ovecsize, nullptr)) {
        if (!md) std::exit(1);
    }
    ~MatchData() {
        if (md) pcre2_match_data_free(md);
    }
    MatchData(const MatchData&) = delete;
    MatchData& operator=(const MatchData&) = delete;
};

std::string build_text_b(int64_t rows) {
    static constexpr const char* methods[4] = {"GET", "POST", "PUT", "DELETE"};
    std::string out;
    out.reserve(static_cast<size_t>(rows) * 96);
    char line[192];
    for (int64_t i = 0; i < rows; ++i) {
        int sec = static_cast<int>(i % 60);
        int r9 = static_cast<int>(i % 9);
        int n = 0;
        if ((i % 90) == 15) {
            n = std::snprintf(
                line, sizeof(line),
                "2026-12-01T12:00:%02dZ WARN worker=%lld msg=ERROR_TIMEOUT elapsed=5000ms status=504\n",
                sec, static_cast<long long>(i));
        } else if ((i % 18) == 3) {
            n = std::snprintf(
                line, sizeof(line),
                "2026-12-01T12:00:%02dZ ERR worker=%lld code=ERROR_CONN:%lld host=srv%lld\n",
                sec, static_cast<long long>(i), static_cast<long long>(1000 + i),
                static_cast<long long>(i % 7));
        } else if (r9 == 1 || r9 == 2 || r9 == 4 || r9 == 7) {
            n = std::snprintf(
                line, sizeof(line),
                "2026-12-01T12:00:%02dZ INFO method=%s path=/api/v1/items/%lld ok latency=12ms\n",
                sec, methods[i % 4], static_cast<long long>(i));
        } else {
            n = std::snprintf(
                line, sizeof(line),
                "2026-12-01T12:00:%02dZ DBG heartbeat tick=%lld pool=default queue_depth=%lld\n",
                sec, static_cast<long long>(i), static_cast<long long>(i % 16));
        }
        if (n < 0) std::exit(1);
        out.append(line, static_cast<size_t>(n));
    }
    return out;
}

std::string build_text_c() {
    std::string out;
    out.reserve(32768);
    char line[128];
    for (int64_t i = 0; i < 200; ++i) {
        int n = std::snprintf(
            line, sizeof(line),
            "TS=2026-12-%02lld %02lld:%02lld:%02lld TOK=abcdefgh%lld ID=%lld\n",
            static_cast<long long>((i % 28) + 1), static_cast<long long>(i % 24),
            static_cast<long long>((i * 3) % 60), static_cast<long long>((i * 7) % 60),
            static_cast<long long>(1000 + i), static_cast<long long>(i % 97));
        if (n < 0) std::exit(1);
        out.append(line, static_cast<size_t>(n));
    }
    for (int64_t i = 0; i < 400; ++i) {
        int n = std::snprintf(
            line, sizeof(line),
            "PAD_ROW_%04lld CPU=%lld%% MEM=%lldMB OK\n",
            static_cast<long long>(i), static_cast<long long>(i % 100),
            static_cast<long long>(128 + (i % 512)));
        if (n < 0) std::exit(1);
        out.append(line, static_cast<size_t>(n));
    }
    return out;
}

std::string build_text_d() {
    static constexpr std::string_view chunk =
        "log: foo_ERROR item=12 bar_error MIX_Error; "
        "\xe4\xb8\xad\xe6\x96\x87\xe6\xb5\x8b\xe8\xaf\x95\xe6\xad\xa3\xe5\x88\x99\xe8\xa1\xa8\xe8\xbe\xbe\xe5\xbc\x8f "
        "\xe6\x80\xa7\xe8\x83\xbd\xe5\x9f\xba\xe5\x87\x86\xe4\xb8\x8e\xe6\xad\xa3\xe7\xa1\xae\xe6\x80\xa7\xe9\xaa\x8c\xe8\xaf\x81;\n";
    std::string out;
    out.reserve(chunk.size() * 65);
    for (int i = 0; i < 65; ++i) {
        out.append(chunk);
    }
    return out;
}

void run_idx(const CompiledRe& re, pcre2_match_data* md, std::string_view s,
             int64_t iters, int64_t& match_count, int64_t& byte_sum) {
    for (int64_t i = 0; i < iters; ++i) {
        size_t pos = 0;
        while (pos <= s.size()) {
            int rc = re.match(s, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE* ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            match_count += 1;
            byte_sum += static_cast<int64_t>(me - ms);
            pos = (me > ms) ? me : ms + 1;
        }
    }
}

void run_sub(const CompiledRe& re, pcre2_match_data* md, std::string_view s,
             int64_t iters, int ngroups, int64_t& match_count, int64_t& byte_sum) {
    for (int64_t i = 0; i < iters; ++i) {
        size_t pos = 0;
        while (pos <= s.size()) {
            int rc = re.match(s, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE* ov = pcre2_get_ovector_pointer(md);
            match_count += 1;
            for (int k = 0; k <= ngroups; ++k) {
                if (ov[2 * k] != PCRE2_UNSET) {
                    byte_sum += static_cast<int64_t>(ov[2 * k + 1] - ov[2 * k]);
                }
            }
            pos = (ov[1] > ov[0]) ? ov[1] : ov[0] + 1;
        }
    }
}

}  // namespace

int main() {
    CompiledRe re_lit("ERROR_TIMEOUT", 0);
    CompiledRe re_pfx("ERROR_[A-Z]+:[0-9]+", 0);
    CompiledRe re_alt("GET|POST|PUT|DELETE", 0);
    CompiledRe re_ts("([0-9]{4})-([0-9]{2})-([0-9]{2}) ([0-9]{2}):([0-9]{2}):([0-9]{2})", 0);
    CompiledRe re_amb("([a-z]+)([a-z]+[0-9]+)", 0);
    CompiledRe re_han("\\p{Han}+", PCRE2_UTF | PCRE2_UCP);
    CompiledRe re_icase("(?i)[a-z]+_error", PCRE2_UTF | PCRE2_UCP);
    MatchData md_guard(16);
    pcre2_match_data* md = md_guard.md;

    std::string text_b = build_text_b(1800);
    std::string text_c = build_text_c();
    std::string text_d = build_text_d();

    int64_t match_count = 0;
    int64_t byte_sum = 0;

    run_idx(re_lit, md, text_b, 150, match_count, byte_sum);
    run_idx(re_pfx, md, text_b, 150, match_count, byte_sum);
    run_idx(re_alt, md, text_b, 80, match_count, byte_sum);
    run_sub(re_ts, md, text_c, 80, 6, match_count, byte_sum);
    run_sub(re_amb, md, text_c, 80, 2, match_count, byte_sum);
    run_idx(re_han, md, text_d, 80, match_count, byte_sum);
    run_idx(re_icase, md, text_d, 80, match_count, byte_sum);

    std::printf("%lld\n%lld\n", static_cast<long long>(match_count),
                static_cast<long long>(byte_sum));
    return 0;
}
