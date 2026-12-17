#include <array>
#include <cstdint>
#include <cstdio>
#include <utility>

namespace {

using Fe = std::array<int64_t, 16>;

void car25519(Fe& o) {
    for (int i = 0; i < 16; i++) {
        int64_t c = o[i] >> 16;
        o[i] &= 65535LL;
        if (i < 15) o[i + 1] += c;
        else o[0] += c * 38LL;
    }
}

void fadd(Fe& o, const Fe& a, const Fe& b) {
    for (int i = 0; i < 16; i++) o[i] = a[i] + b[i];
}

void fsub(Fe& o, const Fe& a, const Fe& b) {
    o[0] = a[0] + 130996LL - b[0];
    for (int i = 1; i < 16; i++) o[i] = a[i] + 131070LL - b[i];
    car25519(o);
}

void fmul(Fe& o, const Fe& a, const Fe& b) {
    std::array<int64_t, 32> t{};
    for (int i = 0; i < 16; i++) {
        int64_t ai = a[i];
        for (int j = 0; j < 16; j++) {
            t[i + j] += ai * b[j];
        }
    }
    for (int i = 0; i < 16; i++) {
        o[i] = t[i] + 38LL * t[i + 16];
    }
    car25519(o);
    car25519(o);
}

void cswap(Fe& p, Fe& q, int64_t bit) {
    if (bit != 0) {
        for (int i = 0; i < 16; i++) std::swap(p[i], q[i]);
    }
}

void finv(Fe& o, const Fe& in_v) {
    Fe c = in_v;
    for (int a = 253; a >= 0; a--) {
        fmul(c, c, c);
        if (a != 2 && a != 4) fmul(c, c, in_v);
    }
    o = c;
}

void pack25519(std::array<int64_t, 32>& o, const Fe& n_in) {
    Fe t = n_in;
    Fe m{};
    car25519(t);
    car25519(t);
    car25519(t);
    for (int pass = 0; pass < 2; pass++) {
        m[0] = t[0] - 65517LL;
        int64_t borrow = 0;
        if (m[0] < 0) {
            m[0] += 65536LL;
            borrow = 1;
        }
        for (int i = 1; i < 15; i++) {
            m[i] = t[i] - 65535LL - borrow;
            if (m[i] < 0) {
                m[i] += 65536LL;
                borrow = 1;
            } else {
                borrow = 0;
            }
        }
        m[15] = t[15] - 32767LL - borrow;
        if (m[15] >= 0) t = m;
    }
    for (int i = 0; i < 16; i++) {
        o[2 * i] = t[i] & 255LL;
        o[2 * i + 1] = (t[i] >> 8) & 255LL;
    }
}

void x25519(std::array<int64_t, 32>& q, const std::array<int64_t, 32>& n_bytes,
            const std::array<int64_t, 32>& p_bytes, const Fe& a24) {
    std::array<int64_t, 32> z = n_bytes;
    z[0] &= 248LL;
    z[31] = (z[31] & 127LL) | 64LL;

    Fe x{}, a{}, b{}, c{}, d{}, e{}, f{};
    for (int i = 0; i < 16; i++) {
        x[i] = p_bytes[2 * i] | (p_bytes[2 * i + 1] << 8);
    }
    x[15] &= 32767LL;
    a[0] = 1;
    b = x;
    d[0] = 1;

    for (int bit_i = 254; bit_i >= 0; bit_i--) {
        int64_t r = (z[bit_i >> 3] >> (bit_i & 7)) & 1LL;
        cswap(a, b, r);
        cswap(c, d, r);
        fadd(e, a, c);
        fsub(a, a, c);
        fadd(c, b, d);
        fsub(b, b, d);
        fmul(d, e, e);
        fmul(f, a, a);
        fmul(a, c, a);
        fmul(c, b, e);
        fadd(e, a, c);
        fsub(a, a, c);
        fmul(b, a, a);
        fsub(c, d, f);
        fmul(a, c, a24);
        fadd(a, a, d);
        fmul(c, c, a);
        fmul(a, d, f);
        fmul(d, b, x);
        fmul(b, e, e);
        cswap(a, b, r);
        cswap(c, d, r);
    }
    e = c;
    finv(c, e);
    fmul(a, a, c);
    pack25519(q, a);
}

}  // namespace

int main() {
    constexpr Fe a24 = {56129LL, 1LL, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    std::array<int64_t, 32> k{};
    std::array<int64_t, 32> u{};
    std::array<int64_t, 32> out{};
    k[0] = 9;
    u[0] = 9;

    for (int step = 0; step < 100; step++) {
        x25519(out, k, u, a24);
        u = k;
        k = out;
    }

    std::printf("100\n");
    for (int i = 0; i < 32; i++) {
        std::printf("%02x", static_cast<unsigned>(k[i]));
    }
    std::printf("\n");
    return 0;
}
