#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

void enc_cp(std::vector<int64_t>& out, int64_t cp) {
    if (cp < 128) {
        out.push_back(cp);
    } else if (cp < 2048) {
        out.push_back(192 | (cp >> 6));
        out.push_back(128 | (cp & 63));
    } else if (cp < 65536) {
        out.push_back(224 | (cp >> 12));
        out.push_back(128 | ((cp >> 6) & 63));
        out.push_back(128 | (cp & 63));
    } else {
        out.push_back(240 | (cp >> 18));
        out.push_back(128 | ((cp >> 12) & 63));
        out.push_back(128 | ((cp >> 6) & 63));
        out.push_back(128 | (cp & 63));
    }
}

}  // namespace

int main() {
    uint64_t rng = 246801357ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::vector<int64_t> src;
    src.reserve(65600);

    while (static_cast<int>(src.size()) < 65520) {
        int64_t r = next_rng() % 100LL;
        if (r < 38) {
            int64_t k = next_rng() % 62LL;
            int64_t cp;
            if (k < 26) cp = 65 + k;
            else if (k < 52) cp = 97 + (k - 26);
            else cp = 48 + (k - 52);
            enc_cp(src, cp);
        } else if (r < 52) {
            int64_t w = next_rng() % 6LL;
            if (w == 0) enc_cp(src, 32);
            else if (w == 1) enc_cp(src, 9);
            else if (w == 2) enc_cp(src, 10);
            else if (w == 3) enc_cp(src, 13);
            else if (w == 4) enc_cp(src, 160);
            else enc_cp(src, 12288);
        } else if (r < 64) {
            int64_t g = next_rng() % 3LL;
            int64_t cp;
            if (g == 0) cp = 192 + (next_rng() % 62LL);
            else if (g == 1) cp = 913 + (next_rng() % 40LL);
            else cp = 1040 + (next_rng() % 64LL);
            enc_cp(src, cp);
        } else if (r < 78) {
            int64_t cp;
            if ((next_rng() & 3LL) == 0) {
                int64_t qi = next_rng() & 3LL;
                if (qi == 0) cp = 8216;
                else if (qi == 1) cp = 8217;
                else if (qi == 2) cp = 8220;
                else cp = 8221;
            } else {
                cp = 65281 + (next_rng() % 94LL);
            }
            enc_cp(src, cp);
        } else if (r < 90) {
            enc_cp(src, 19968 + (next_rng() % 512LL));
        } else if (r < 97) {
            enc_cp(src, 128512 + (next_rng() % 64LL));
        } else {
            int64_t inv = next_rng() % 4LL;
            if (inv == 0) {
                src.push_back(128 + (next_rng() % 64LL));
            } else if (inv == 1) {
                src.push_back(192);
                src.push_back(175);
            } else if (inv == 2) {
                src.push_back(237);
                src.push_back(160);
                src.push_back(128);
            } else {
                src.push_back(244);
                src.push_back(144);
                src.push_back(128);
                src.push_back(128);
            }
        }
    }

    int n = static_cast<int>(src.size());
    std::vector<int64_t> out_buf(n * 3);
    int64_t total_out = 0;
    int64_t ck = 0;

    for (int rnd = 0; rnd < 40; rnd++) {
        int i = 0;
        int olen = 0;
        int in_ws = 1;
        while (i < n) {
            int64_t b0 = src[i];
            int64_t cp = 65533;
            int adv = 1;
            if (b0 < 128) {
                cp = b0;
                adv = 1;
            } else if (b0 >= 194 && b0 <= 223) {
                if (i + 1 < n && (src[i + 1] & 192) == 128) {
                    cp = ((b0 & 31) << 6) | (src[i + 1] & 63);
                    adv = 2;
                }
            } else if (b0 >= 224 && b0 <= 239) {
                if (i + 2 < n && (src[i + 1] & 192) == 128 && (src[i + 2] & 192) == 128) {
                    int64_t c = ((b0 & 15) << 12) | ((src[i + 1] & 63) << 6) | (src[i + 2] & 63);
                    if (c >= 2048 && (c < 55296 || c > 57343)) {
                        cp = c;
                        adv = 3;
                    }
                }
            } else if (b0 >= 240 && b0 <= 244) {
                if (i + 3 < n && (src[i + 1] & 192) == 128 && (src[i + 2] & 192) == 128 && (src[i + 3] & 192) == 128) {
                    int64_t c = ((b0 & 7) << 18) | ((src[i + 1] & 63) << 12) | ((src[i + 2] & 63) << 6) | (src[i + 3] & 63);
                    if (c >= 65536 && c <= 1114111) {
                        cp = c;
                        adv = 4;
                    }
                }
            }
            i += adv;

            if (cp == 32 || cp == 9 || cp == 10 || cp == 13 || cp == 160 || cp == 12288) {
                if (in_ws == 0) {
                    out_buf[olen++] = 32;
                    in_ws = 1;
                }
                continue;
            }
            in_ws = 0;
            if (cp >= 65281 && cp <= 65374) {
                cp -= 65248;
            }
            if (cp >= 65 && cp <= 90) {
                cp += 32;
            } else if ((cp >= 192 && cp <= 214) || (cp >= 216 && cp <= 222)) {
                cp += 32;
            } else if ((cp >= 913 && cp <= 929) || (cp >= 931 && cp <= 939)) {
                cp += 32;
            } else if (cp >= 1040 && cp <= 1071) {
                cp += 32;
            } else if (cp == 8216 || cp == 8217) {
                cp = 39;
            } else if (cp == 8220 || cp == 8221) {
                cp = 34;
            }

            if (cp < 128) {
                out_buf[olen++] = cp;
            } else if (cp < 2048) {
                out_buf[olen++] = 192 | (cp >> 6);
                out_buf[olen++] = 128 | (cp & 63);
            } else if (cp < 65536) {
                out_buf[olen++] = 224 | (cp >> 12);
                out_buf[olen++] = 128 | ((cp >> 6) & 63);
                out_buf[olen++] = 128 | (cp & 63);
            } else {
                out_buf[olen++] = 240 | (cp >> 18);
                out_buf[olen++] = 128 | ((cp >> 12) & 63);
                out_buf[olen++] = 128 | ((cp >> 6) & 63);
                out_buf[olen++] = 128 | (cp & 63);
            }
        }

        int64_t h = olen;
        for (int j = 0; j < olen; j++) {
            h = (h * 131LL + out_buf[j]) % MOD_V;
        }
        total_out += olen;
        ck = (ck * 31LL + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_out), static_cast<long long>(ck));
    return 0;
}
