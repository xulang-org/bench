// Software byte-algebra AES peer (matching aes_software.h / aes_software.rs).
#pragma once

#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace aes_sw {

inline constexpr uint8_t xtime(uint8_t a) {
    uint8_t r = static_cast<uint8_t>(a << 1);
    if ((a & 128u) != 0) {
        r ^= 27u;
    }
    return r;
}

inline constexpr uint8_t rotl8(uint8_t x, int n) {
    return static_cast<uint8_t>((x << n) | (x >> (8 - n)));
}

inline std::array<uint8_t, 256> make_sbox() {
    std::array<uint8_t, 256> sbox{};
    uint8_t p = 1;
    uint8_t q = 1;
    while (true) {
        uint8_t old = p;
        uint8_t hi = (old & 128u) != 0 ? 27u : 0u;
        p = static_cast<uint8_t>(old ^ static_cast<uint8_t>(old << 1) ^ hi);
        q ^= static_cast<uint8_t>(q << 1);
        q ^= static_cast<uint8_t>(q << 2);
        q ^= static_cast<uint8_t>(q << 4);
        if ((q & 128u) != 0) {
            q ^= 9u;
        }
        uint8_t xformed = static_cast<uint8_t>(
            q ^ rotl8(q, 1) ^ rotl8(q, 2) ^ rotl8(q, 3) ^ rotl8(q, 4));
        sbox[p] = static_cast<uint8_t>(xformed ^ 99u);
        if (p == 1) {
            break;
        }
    }
    sbox[0] = 99u;
    return sbox;
}

inline uint8_t rcon(int n) {
    uint8_t c = 1;
    for (int i = 1; i < n; ++i) {
        c = xtime(c);
    }
    return c;
}

inline std::vector<uint8_t> expand_key(const std::vector<uint8_t>& key,
                                       const std::array<uint8_t, 256>& sbox) {
    int nk = static_cast<int>(key.size()) / 4;
    if (nk <= 0) {
        return {};
    }
    int nr = 10;
    if (nk == 6) {
        nr = 12;
    } else if (nk == 8) {
        nr = 14;
    }
    int total = 4 * (nr + 1);
    std::vector<uint8_t> w;
    w.reserve(static_cast<size_t>(total * 4));
    for (uint8_t b : key) {
        w.push_back(b);
    }
    for (int i = nk; i < total; ++i) {
        uint8_t t0 = w[static_cast<size_t>((i - 1) * 4)];
        uint8_t t1 = w[static_cast<size_t>((i - 1) * 4 + 1)];
        uint8_t t2 = w[static_cast<size_t>((i - 1) * 4 + 2)];
        uint8_t t3 = w[static_cast<size_t>((i - 1) * 4 + 3)];
        bool rot = false;
        bool sub = false;
        int rc = 0;
        if (nk == 4) {
            if (i % 4 == 0) {
                rot = true;
                rc = i / 4;
            }
        } else if (nk == 6) {
            if (i % 6 == 0) {
                rot = true;
                rc = i / 6;
            }
        } else if (nk == 8) {
            if (i % 8 == 0) {
                rot = true;
                rc = i / 8;
            }
            if (i % 8 == 4) {
                sub = true;
            }
        }
        if (rot) {
            uint8_t tmp = t0;
            t0 = static_cast<uint8_t>(sbox[t1] ^ rcon(rc));
            t1 = sbox[t2];
            t2 = sbox[t3];
            t3 = sbox[tmp];
        } else if (sub) {
            t0 = sbox[t0];
            t1 = sbox[t1];
            t2 = sbox[t2];
            t3 = sbox[t3];
        }
        size_t base = static_cast<size_t>((i - nk) * 4);
        w.push_back(static_cast<uint8_t>(w[base] ^ t0));
        w.push_back(static_cast<uint8_t>(w[base + 1] ^ t1));
        w.push_back(static_cast<uint8_t>(w[base + 2] ^ t2));
        w.push_back(static_cast<uint8_t>(w[base + 3] ^ t3));
    }
    return w;
}

inline void shift_rows(std::array<uint8_t, 16>& s) {
    uint8_t t = s[1];
    s[1] = s[5];
    s[5] = s[9];
    s[9] = s[13];
    s[13] = t;

    uint8_t t0 = s[2];
    uint8_t t1 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = t0;
    s[14] = t1;

    uint8_t t3 = s[15];
    s[15] = s[11];
    s[11] = s[7];
    s[7] = s[3];
    s[3] = t3;
}

inline void inv_shift_rows(std::array<uint8_t, 16>& s) {
    uint8_t t = s[13];
    s[13] = s[9];
    s[9] = s[5];
    s[5] = s[1];
    s[1] = t;

    uint8_t t0 = s[2];
    uint8_t t1 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = t0;
    s[14] = t1;

    uint8_t t3 = s[3];
    s[3] = s[7];
    s[7] = s[11];
    s[11] = s[15];
    s[15] = t3;
}

struct Cipher {
    int nr;
    std::vector<uint8_t> rk;
    std::array<uint8_t, 256> sbox;
    std::array<uint8_t, 256> inv;

    static Cipher create(const std::vector<uint8_t>& key) {
        auto sbox = make_sbox();
        std::array<uint8_t, 256> inv{};
        for (size_t i = 0; i < 256; ++i) {
            inv[sbox[i]] = static_cast<uint8_t>(i);
        }
        int nr = static_cast<int>(key.size()) / 4 + 6;
        return Cipher{nr, expand_key(key, sbox), sbox, inv};
    }

    std::array<uint8_t, 16> encrypt(const std::array<uint8_t, 16>& src) const {
        std::array<uint8_t, 16> s = src;
        for (size_t i = 0; i < 16; ++i) {
            s[i] ^= rk[i];
        }
        for (int r = 1; r < nr; ++r) {
            for (size_t i = 0; i < 16; ++i) {
                s[i] = sbox[s[i]];
            }
            shift_rows(s);
            for (int col = 0; col < 4; ++col) {
                size_t mi = static_cast<size_t>(4 * col);
                uint8_t s0 = s[mi];
                uint8_t s1 = s[mi + 1];
                uint8_t s2 = s[mi + 2];
                uint8_t s3 = s[mi + 3];
                uint8_t t0 = xtime(s0);
                uint8_t t1 = xtime(s1);
                uint8_t t2 = xtime(s2);
                uint8_t t3 = xtime(s3);
                s[mi] = static_cast<uint8_t>(t0 ^ (t1 ^ s1) ^ s2 ^ s3);
                s[mi + 1] = static_cast<uint8_t>(s0 ^ t1 ^ (t2 ^ s2) ^ s3);
                s[mi + 2] = static_cast<uint8_t>(s0 ^ s1 ^ t2 ^ (t3 ^ s3));
                s[mi + 3] = static_cast<uint8_t>((t0 ^ s0) ^ s1 ^ s2 ^ t3);
            }
            size_t off = static_cast<size_t>(r * 16);
            for (size_t i = 0; i < 16; ++i) {
                s[i] ^= rk[off + i];
            }
        }
        for (size_t i = 0; i < 16; ++i) {
            s[i] = sbox[s[i]];
        }
        shift_rows(s);
        size_t last = static_cast<size_t>(nr * 16);
        for (size_t i = 0; i < 16; ++i) {
            s[i] ^= rk[last + i];
        }
        return s;
    }

    std::array<uint8_t, 16> decrypt(const std::array<uint8_t, 16>& src) const {
        std::array<uint8_t, 16> s = src;
        size_t last = static_cast<size_t>(nr * 16);
        for (size_t i = 0; i < 16; ++i) {
            s[i] ^= rk[last + i];
        }
        inv_shift_rows(s);
        for (size_t i = 0; i < 16; ++i) {
            s[i] = inv[s[i]];
        }
        for (int r = nr - 1; r > 0; --r) {
            size_t off = static_cast<size_t>(r * 16);
            for (size_t i = 0; i < 16; ++i) {
                s[i] ^= rk[off + i];
            }
            for (int col = 0; col < 4; ++col) {
                size_t mi = static_cast<size_t>(4 * col);
                uint8_t s0 = s[mi];
                uint8_t s1 = s[mi + 1];
                uint8_t s2 = s[mi + 2];
                uint8_t s3 = s[mi + 3];
                uint8_t a2 = xtime(s0), a4 = xtime(a2), a8 = xtime(a4);
                uint8_t b2 = xtime(s1), b4 = xtime(b2), b8 = xtime(b4);
                uint8_t z2 = xtime(s2), z4 = xtime(z2), z8 = xtime(z4);
                uint8_t d2 = xtime(s3), d4 = xtime(d2), d8 = xtime(d4);
                s[mi] = static_cast<uint8_t>(a8 ^ a4 ^ a2 ^ b8 ^ b2 ^ s1 ^ z8 ^ z4 ^ s2 ^ d8 ^ s3);
                s[mi + 1] = static_cast<uint8_t>(a8 ^ s0 ^ b8 ^ b4 ^ b2 ^ z8 ^ z2 ^ s2 ^ d8 ^ d4 ^ s3);
                s[mi + 2] = static_cast<uint8_t>(a8 ^ a4 ^ s0 ^ b8 ^ s1 ^ z8 ^ z4 ^ z2 ^ d8 ^ d2 ^ s3);
                s[mi + 3] = static_cast<uint8_t>(a8 ^ a2 ^ s0 ^ b8 ^ b4 ^ s1 ^ z8 ^ s2 ^ d8 ^ d4 ^ d2);
            }
            inv_shift_rows(s);
            for (size_t i = 0; i < 16; ++i) {
                s[i] = inv[s[i]];
            }
        }
        for (size_t i = 0; i < 16; ++i) {
            s[i] ^= rk[i];
        }
        return s;
    }
};

inline void aes_bench(int bits, int op) {
    std::vector<uint8_t> key;
    key.reserve(static_cast<size_t>(bits / 8));
    for (int i = 0; i < bits / 8; ++i) {
        key.push_back(static_cast<uint8_t>(i));
    }
    std::array<uint8_t, 16> block{};
    for (size_t i = 0; i < 16; ++i) {
        block[i] = static_cast<uint8_t>(i * 17);
    }
    if (op == 2) {
        int64_t sum = 0;
        for (int i = 0; i < 10000; ++i) {
            key[0] = static_cast<uint8_t>(i & 255);
            Cipher c = Cipher::create(key);
            sum += static_cast<int64_t>(c.rk[c.rk.size() - 16 + static_cast<size_t>(i & 15)]);
        }
        std::printf("%lld\n", static_cast<long long>(sum));
    } else {
        Cipher c = Cipher::create(key);
        for (int i = 0; i < 100000; ++i) {
            block = (op == 0) ? c.encrypt(block) : c.decrypt(block);
        }
        for (size_t i = 0; i < 16; ++i) {
            std::printf("%02x", static_cast<unsigned>(block[i]));
        }
        std::putchar('\n');
    }
}

}  // namespace aes_sw
