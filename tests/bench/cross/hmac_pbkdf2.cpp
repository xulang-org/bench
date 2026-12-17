#include <array>
#include <bit>
#include <cstdint>
#include <cstdio>
#include <string_view>

namespace {

constexpr uint64_t MASK32 = 4294967295ULL;

inline uint64_t rotr32(uint64_t x, int n) {
    return std::rotr(static_cast<uint32_t>(x), n);
}

void sha256_block(std::array<uint64_t, 8>& state, const uint64_t* blk, int off,
                  std::array<uint64_t, 64>& w, const std::array<uint64_t, 64>& kv) {
    for (int t = 0; t < 16; t++) {
        int j = off + t * 4;
        w[t] = (blk[j] << 24) | (blk[j + 1] << 16) | (blk[j + 2] << 8) | blk[j + 3];
    }
    for (int t = 16; t < 64; t++) {
        uint64_t w15 = w[t - 15], w2 = w[t - 2];
        uint64_t s0 = rotr32(w15, 7) ^ rotr32(w15, 18) ^ (w15 >> 3);
        uint64_t s1 = rotr32(w2, 17) ^ rotr32(w2, 19) ^ (w2 >> 10);
        w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & MASK32;
    }
    uint64_t a = state[0], b = state[1], c = state[2], d = state[3];
    uint64_t e = state[4], f = state[5], g = state[6], h = state[7];
    for (int t = 0; t < 64; t++) {
        uint64_t bs1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        uint64_t ch = (e & f) ^ ((e ^ MASK32) & g);
        uint64_t temp1 = (h + bs1 + ch + kv[t] + w[t]) & MASK32;
        uint64_t bs0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        uint64_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint64_t temp2 = (bs0 + maj) & MASK32;
        h = g; g = f; f = e; e = (d + temp1) & MASK32;
        d = c; c = b; b = a; a = (temp1 + temp2) & MASK32;
    }
    state[0] = (state[0] + a) & MASK32;
    state[1] = (state[1] + b) & MASK32;
    state[2] = (state[2] + c) & MASK32;
    state[3] = (state[3] + d) & MASK32;
    state[4] = (state[4] + e) & MASK32;
    state[5] = (state[5] + f) & MASK32;
    state[6] = (state[6] + g) & MASK32;
    state[7] = (state[7] + h) & MASK32;
}

void sha256_compute(const uint64_t* msg, int mlen, std::array<uint64_t, 8>& state,
                    std::array<uint64_t, 128>& pad, std::array<uint64_t, 64>& w,
                    const std::array<uint64_t, 64>& kv, const std::array<uint64_t, 8>& iv,
                    std::array<uint64_t, 32>& out) {
    state = iv;
    int pos = 0;
    while (pos + 64 <= mlen) {
        sha256_block(state, msg, pos, w, kv);
        pos += 64;
    }
    int rem = mlen - pos;
    for (int pi = 0; pi < rem; pi++) pad[pi] = msg[pos + pi];
    pad[rem] = 128;
    int total_len = rem >= 56 ? 128 : 64;
    for (int pi = rem + 1; pi < total_len - 8; pi++) pad[pi] = 0;
    uint64_t bitlen = static_cast<uint64_t>(mlen) * 8ULL;
    for (int bi = 0; bi < 8; bi++) pad[total_len - 8 + bi] = (bitlen >> ((7 - bi) * 8)) & 255ULL;
    sha256_block(state, pad.data(), 0, w, kv);
    if (total_len == 128) sha256_block(state, pad.data(), 64, w, kv);
    for (int i = 0; i < 8; i++) {
        uint64_t sv = state[i];
        out[i * 4] = (sv >> 24) & 255ULL;
        out[i * 4 + 1] = (sv >> 16) & 255ULL;
        out[i * 4 + 2] = (sv >> 8) & 255ULL;
        out[i * 4 + 3] = sv & 255ULL;
    }
}

void hmac_sha256(const uint64_t* key, int klen, const uint64_t* msg, int mlen,
                 std::array<uint64_t, 64>& ipad, std::array<uint64_t, 64>& opad,
                 std::array<uint64_t, 256>& inner_buf, std::array<uint64_t, 256>& outer_buf,
                 std::array<uint64_t, 32>& inner_hash, std::array<uint64_t, 8>& state,
                 std::array<uint64_t, 128>& pad, std::array<uint64_t, 64>& w,
                 const std::array<uint64_t, 64>& kv, const std::array<uint64_t, 8>& iv,
                 std::array<uint64_t, 32>& out) {
    for (int i = 0; i < 64; i++) {
        uint64_t kb = i < klen ? key[i] : 0ULL;
        ipad[i] = kb ^ 54ULL;
        opad[i] = kb ^ 92ULL;
        inner_buf[i] = ipad[i];
        outer_buf[i] = opad[i];
    }
    for (int i = 0; i < mlen; i++) inner_buf[64 + i] = msg[i];
    sha256_compute(inner_buf.data(), 64 + mlen, state, pad, w, kv, iv, inner_hash);
    for (int i = 0; i < 32; i++) outer_buf[64 + i] = inner_hash[i];
    sha256_compute(outer_buf.data(), 96, state, pad, w, kv, iv, out);
}

void push_lit(uint64_t* buf, int& len, std::string_view s) {
    for (unsigned char c : s) buf[len++] = static_cast<uint64_t>(c);
}

void push_nd(uint64_t* buf, int& len, int64_t v, int digits) {
    std::array<uint64_t, 8> tmp{};
    int64_t x = v;
    for (int i = digits - 1; i >= 0; i--) {
        tmp[i] = 48ULL + static_cast<uint64_t>(x % 10);
        x /= 10;
    }
    for (int i = 0; i < digits; i++) buf[len++] = tmp[i];
}

}  // namespace

int main() {
    constexpr std::array<uint64_t, 8> iv = {
        1779033703ULL, 3144134277ULL, 1013904242ULL, 2773480762ULL,
        1359893119ULL, 2600822924ULL, 528734635ULL, 1541459225ULL,
    };
    constexpr std::array<uint64_t, 64> kv = {
        1116352408ULL, 1899447441ULL, 3049323471ULL, 3921009573ULL, 961987163ULL, 1508970993ULL, 2453635748ULL, 2870763221ULL,
        3624381080ULL, 310598401ULL, 607225278ULL, 1426881987ULL, 1925078388ULL, 2162078206ULL, 2614888103ULL, 3248222580ULL,
        3835390401ULL, 4022224774ULL, 264347078ULL, 604807628ULL, 770255983ULL, 1249150122ULL, 1555081692ULL, 1996064986ULL,
        2554220882ULL, 2821834349ULL, 2952996808ULL, 3210313671ULL, 3336571891ULL, 3584528711ULL, 113926993ULL, 338241895ULL,
        666307205ULL, 773529912ULL, 1294757372ULL, 1396182291ULL, 1695183700ULL, 1986661051ULL, 2177026350ULL, 2456956037ULL,
        2730485921ULL, 2820302411ULL, 3259730800ULL, 3345764771ULL, 3516065817ULL, 3600352804ULL, 4094571909ULL, 275423344ULL,
        430227734ULL, 506948616ULL, 659060556ULL, 883997877ULL, 958139571ULL, 1322822218ULL, 1537002063ULL, 1747873779ULL,
        1955562222ULL, 2024104815ULL, 2227730452ULL, 2361852424ULL, 2428436474ULL, 2756734187ULL, 3204031479ULL, 3329325298ULL,
    };

    std::array<uint64_t, 8> state{};
    std::array<uint64_t, 64> w{};
    std::array<uint64_t, 128> pad{};
    std::array<uint64_t, 64> ipad{};
    std::array<uint64_t, 64> opad{};
    std::array<uint64_t, 256> inner_buf{};
    std::array<uint64_t, 256> outer_buf{};
    std::array<uint64_t, 32> inner_hash{};
    std::array<uint64_t, 32> dk{};
    std::array<uint64_t, 32> u_buf{};
    std::array<uint64_t, 32> acc{};
    std::array<uint64_t, 64> pw{};
    std::array<uint64_t, 64> salt{};
    std::array<uint64_t, 64> key{};
    std::array<uint64_t, 128> msg{};
    int64_t ops = 0;

    for (int64_t i = 0; i < 80; i++) {
        int pw_len = 0, salt_len = 0;
        push_lit(pw.data(), pw_len, "xu-pass-");
        push_nd(pw.data(), pw_len, i, 3);
        push_lit(pw.data(), pw_len, "-secret");

        push_lit(salt.data(), salt_len, "salt-");
        push_nd(salt.data(), salt_len, i * 7, 4);
        push_lit(salt.data(), salt_len, "-v1");
        salt[salt_len++] = 0;
        salt[salt_len++] = 0;
        salt[salt_len++] = 0;
        salt[salt_len++] = 1;

        hmac_sha256(pw.data(), pw_len, salt.data(), salt_len, ipad, opad, inner_buf, outer_buf, inner_hash, state, pad, w, kv, iv, u_buf);
        dk = u_buf;
        for (int it = 1; it < 1000; it++) {
            hmac_sha256(pw.data(), pw_len, u_buf.data(), 32, ipad, opad, inner_buf, outer_buf, inner_hash, state, pad, w, kv, iv, u_buf);
            for (int bi = 0; bi < 32; bi++) dk[bi] ^= u_buf[bi];
        }
        for (int bi = 0; bi < 32; bi++) acc[bi] ^= dk[bi];
        ops++;
    }

    for (int64_t i = 0; i < 200; i++) {
        int klen = 0, mlen = 0;
        push_lit(key.data(), klen, "jwt-hmac-key-");
        push_nd(key.data(), klen, i % 16, 2);

        push_lit(msg.data(), mlen, "eyJhbGciOiJIUzI1NiJ9.sub=user_");
        push_nd(msg.data(), mlen, i, 4);
        push_lit(msg.data(), mlen, "&seq=");
        push_nd(msg.data(), mlen, i * 37, 5);

        hmac_sha256(key.data(), klen, msg.data(), mlen, ipad, opad, inner_buf, outer_buf, inner_hash, state, pad, w, kv, iv, u_buf);
        for (int bi = 0; bi < 32; bi++) acc[bi] ^= u_buf[bi];
        ops++;
    }

    std::printf("%lld\n", static_cast<long long>(ops));
    for (int i = 0; i < 32; i++) std::printf("%02x", static_cast<unsigned>(acc[i]));
    std::putchar('\n');
    return 0;
}
