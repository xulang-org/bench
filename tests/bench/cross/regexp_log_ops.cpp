#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <string_view>
#include <vector>

namespace {

struct CompiledRe {
    pcre2_code* code = nullptr;
    bool has_jit = false;

    explicit CompiledRe(const char* pat) {
        int errcode = 0;
        PCRE2_SIZE erroff = 0;
        code = pcre2_compile(reinterpret_cast<PCRE2_SPTR>(pat),
                             PCRE2_ZERO_TERMINATED, 0, &errcode, &erroff, nullptr);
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

std::string build_text(int64_t rows) {
    std::string out;
    out.reserve(static_cast<size_t>(rows) * 80);
    char line[128];
    for (int64_t i = 0; i < rows; ++i) {
        int n = std::snprintf(
            line, sizeof(line),
            "node_id=%lld, region=us_east_%lld; ver=%lld.%lld | tags=alpha,beta,gamma\n",
            static_cast<long long>(i + 100), static_cast<long long>((i % 9) + 1),
            static_cast<long long>((i % 9) + 1), static_cast<long long>((i * 7 + 3) % 99));
        if (n < 0) std::exit(1);
        out.append(line, static_cast<size_t>(n));
    }
    return out;
}

}  // namespace

int main() {
    CompiledRe re_kv("[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+");
    CompiledRe re_sep("[,;| \n]+");
    CompiledRe re_ver("([0-9]+)\\.([0-9]+)");
    MatchData md_guard(16);
    pcre2_match_data* md = md_guard.md;

    std::string text = build_text(36);
    std::vector<std::string_view> slices;
    slices.reserve(256);

    const size_t sub_cap = text.size() * 2 + 256;
    std::string buf1(sub_cap, '\0');
    std::string buf2(sub_cap, '\0');

    int64_t count = 0;
    int64_t checksum = 0;

    for (int64_t i = 0; i < 1200; ++i) {
        slices.clear();
        size_t pos = 0;
        while (pos <= text.size()) {
            int rc = re_kv.match(text, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE* ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            slices.emplace_back(text.data() + ms, me - ms);
            pos = (me > ms) ? me : ms + 1;
        }
        count += static_cast<int64_t>(slices.size());
        checksum += static_cast<int64_t>(slices.size());
        if (!slices.empty()) {
            checksum += static_cast<int64_t>(slices.front().size() + slices.back().size());
        }

        slices.clear();
        pos = 0;
        size_t last = 0;
        while (pos <= text.size()) {
            int rc = re_sep.match(text, pos, md);
            if (rc < 0) break;
            PCRE2_SIZE* ov = pcre2_get_ovector_pointer(md);
            size_t ms = ov[0], me = ov[1];
            slices.emplace_back(text.data() + last, ms - last);
            last = me;
            pos = (me > ms) ? me : ms + 1;
        }
        slices.emplace_back(text.data() + last, text.size() - last);
        count += static_cast<int64_t>(slices.size());
        checksum += static_cast<int64_t>(slices.size());
        if (!slices.empty()) {
            checksum += static_cast<int64_t>(slices.front().size());
        }

        PCRE2_SIZE olen1 = sub_cap;
        uint32_t sopts1 = PCRE2_SUBSTITUTE_GLOBAL | PCRE2_SUBSTITUTE_EXTENDED |
                          (re_ver.has_jit ? 0u : PCRE2_NO_JIT);
        int rc1 = pcre2_substitute(
            re_ver.code, reinterpret_cast<PCRE2_SPTR>(text.data()), text.size(), 0,
            sopts1, nullptr, nullptr, reinterpret_cast<PCRE2_SPTR>("v$1:$2"), 6,
            reinterpret_cast<PCRE2_UCHAR*>(buf1.data()), &olen1);
        if (rc1 < 0) std::exit(1);

        PCRE2_SIZE olen2 = sub_cap;
        uint32_t sopts2 = PCRE2_SUBSTITUTE_GLOBAL | (re_kv.has_jit ? 0u : PCRE2_NO_JIT);
        int rc2 = pcre2_substitute(
            re_kv.code, reinterpret_cast<PCRE2_SPTR>(buf1.data()), olen1, 0,
            sopts2, nullptr, nullptr, reinterpret_cast<PCRE2_SPTR>("KEY=0"), 5,
            reinterpret_cast<PCRE2_UCHAR*>(buf2.data()), &olen2);
        if (rc2 < 0) std::exit(1);

        checksum += static_cast<int64_t>(olen1 + olen2);
        if (olen2 > 0) {
            checksum += static_cast<int64_t>(static_cast<unsigned char>(buf2[0])) +
                        static_cast<int64_t>(static_cast<unsigned char>(buf2[olen2 - 1]));
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(count), static_cast<long long>(checksum));
    return 0;
}
