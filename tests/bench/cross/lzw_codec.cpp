#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string_view>
#include <vector>

enum : uint32_t {
    LZW_CLEAR = 256,
    LZW_EOF = 257,
    LZW_MAX_WIDTH = 12,
    LZW_MAX_CODE = 4095,
    LZW_INVALID = 65535
};

static void emit_lsb(std::vector<uint8_t>& out, uint32_t code, uint32_t width, uint32_t& bits, uint32_t& nbits) {
    bits |= code << nbits;
    nbits += width;
    while (nbits >= 8) {
        out.push_back(static_cast<uint8_t>(bits & 0xFFu));
        bits >>= 8;
        nbits -= 8;
    }
}

static std::vector<uint8_t> lzw_encode(const std::vector<uint8_t>& src) {
    std::vector<uint8_t> out;
    out.reserve(src.size() + 64);

    uint32_t width = 9;
    uint32_t hi = LZW_EOF;
    uint32_t overflow = 1u << width;
    uint32_t bits = 0;
    uint32_t nbits = 0;

    std::array<uint16_t, 4096> head{};
    std::array<uint32_t, 4096> keys{};
    std::array<uint16_t, 4096> vals{};
    std::array<uint16_t, 4096> next{};
    uint16_t entry_count = 0;

    uint32_t saved = LZW_INVALID;
    size_t i = 0;
    if (!src.empty()) {
        emit_lsb(out, LZW_CLEAR, width, bits, nbits);
        saved = src[0];
        i = 1;
    }

    while (i < src.size()) {
        uint32_t lit = src[i];
        uint32_t key = (saved << 8) | lit;
        uint32_t h = (key * 31u) & 4095u;
        int found = -1;
        uint16_t cur = head[h];
        while (cur > 0) {
            uint16_t idx = static_cast<uint16_t>(cur - 1u);
            if (keys[idx] == key) {
                found = static_cast<int>(idx);
                break;
            }
            cur = next[idx];
        }
        if (found >= 0) {
            saved = vals[found];
            i++;
            continue;
        }
        emit_lsb(out, saved, width, bits, nbits);
        saved = lit;
        hi++;
        bool out_of = false;
        if (hi == overflow) {
            width++;
            overflow <<= 1;
        }
        if (hi == LZW_MAX_CODE) {
            emit_lsb(out, LZW_CLEAR, width, bits, nbits);
            width = 9;
            hi = LZW_EOF;
            overflow = LZW_CLEAR * 2u;
            head.fill(0);
            entry_count = 0;
            out_of = true;
        }
        if (!out_of) {
            uint16_t idx = entry_count++;
            keys[idx] = key;
            vals[idx] = static_cast<uint16_t>(hi);
            next[idx] = head[h];
            head[h] = entry_count;
        }
        i++;
    }

    if (saved != LZW_INVALID) {
        emit_lsb(out, saved, width, bits, nbits);
        hi++;
        if (hi == overflow) {
            width++;
            overflow <<= 1;
        }
        if (hi == LZW_MAX_CODE) {
            emit_lsb(out, LZW_CLEAR, width, bits, nbits);
            width = 9;
            hi = LZW_EOF;
            overflow = LZW_CLEAR * 2u;
        }
    } else {
        emit_lsb(out, LZW_CLEAR, width, bits, nbits);
    }

    emit_lsb(out, LZW_EOF, width, bits, nbits);
    if (nbits > 0) {
        out.push_back(static_cast<uint8_t>(bits & 0xFFu));
    }
    return out;
}

static std::vector<uint8_t> lzw_decode(const std::vector<uint8_t>& src) {
    std::vector<uint8_t> out;
    out.reserve(src.size() * 4 + 64);

    uint32_t width = 9;
    uint32_t hi = LZW_EOF;
    uint32_t overflow = 1u << width;
    uint32_t last = LZW_INVALID;
    uint32_t bits = 0;
    uint32_t nbits = 0;
    size_t pos = 0;

    std::array<uint16_t, 4096> prefix{};
    std::array<uint8_t, 4096> suffix{};
    std::array<uint8_t, 4096> stack{};

    for (;;) {
        while (nbits < width) {
            if (pos >= src.size()) std::exit(1);
            bits |= static_cast<uint32_t>(src[pos++]) << nbits;
            nbits += 8;
        }
        uint32_t code = bits & ((1u << width) - 1u);
        bits >>= width;
        nbits -= width;

        if (code < LZW_CLEAR) {
            out.push_back(static_cast<uint8_t>(code));
            if (last != LZW_INVALID) {
                suffix[hi] = static_cast<uint8_t>(code);
                prefix[hi] = static_cast<uint16_t>(last);
            }
        } else {
            if (code == LZW_CLEAR) {
                width = 9;
                hi = LZW_EOF;
                overflow = 1u << width;
                last = LZW_INVALID;
                continue;
            }
            if (code == LZW_EOF) {
                break;
            }
            if (code > hi) std::exit(1);

            size_t sp = 0;
            uint32_t c = code;
            if (code == hi && last != LZW_INVALID) {
                c = last;
                while (c >= LZW_CLEAR) {
                    c = prefix[c];
                }
                stack[sp++] = static_cast<uint8_t>(c);
                c = last;
            }
            while (c >= LZW_CLEAR) {
                stack[sp++] = suffix[c];
                c = prefix[c];
            }
            stack[sp++] = static_cast<uint8_t>(c);

            uint8_t first_byte = stack[sp - 1];
            while (sp > 0) {
                out.push_back(stack[--sp]);
            }
            if (last != LZW_INVALID) {
                suffix[hi] = first_byte;
                prefix[hi] = static_cast<uint16_t>(last);
            }
        }

        last = code;
        hi++;
        if (hi >= overflow) {
            if (width == LZW_MAX_WIDTH) {
                last = LZW_INVALID;
                hi--;
            } else {
                width++;
                overflow <<= 1;
            }
        }
    }

    return out;
}

int main() {
    constexpr std::string_view base = "TOBEORNOTTOBEORTOBEORNOT#";
    std::vector<uint8_t> payload;
    payload.reserve(base.size() * 16);
    for (int k = 0; k < 16; k++) {
        payload.insert(payload.end(), base.begin(), base.end());
    }

    int64_t total = 0;
    for (int i = 0; i < 2500; i++) {
        std::vector<uint8_t> enc = lzw_encode(payload);
        std::vector<uint8_t> dec = lzw_decode(enc);
        total += static_cast<int64_t>(enc.size()) + static_cast<int64_t>(dec.size());
        if (i == 0) {
            total += static_cast<int64_t>(dec.front()) + static_cast<int64_t>(dec.back());
        }
    }
    std::printf("%lld\n", static_cast<long long>(total));
    return 0;
}
