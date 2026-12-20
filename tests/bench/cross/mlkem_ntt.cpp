#include <array>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int Q = 3329;
constexpr int K_DIM = 3;
constexpr int ROUNDS = 800;

int bitrev7(int x) {
    int r = 0;
    for (int i = 0; i < 7; ++i) r = (r << 1) | ((x >> i) & 1);
    return r;
}

inline int mod_q(int a) {
    int r = a % Q;
    return r < 0 ? r + Q : r;
}

void ntt_fwd(int* a, const std::array<int, 128>& zetas) {
    size_t k = 1;
    for (int len = 128; len >= 2; len >>= 1) {
        for (int start = 0; start < 256; start += len * 2) {
            int z = zetas[k++];
            for (int j = start; j < start + len; ++j) {
                int t = (z * a[j + len]) % Q;
                int u = a[j];
                int hi = u + t;
                if (hi >= Q) hi -= Q;
                int lo = u - t;
                if (lo < 0) lo += Q;
                a[j] = hi;
                a[j + len] = lo;
            }
        }
    }
}

void ntt_inv(int* a, const std::array<int, 128>& zetas) {
    size_t k = 127;
    for (int len = 2; len <= 128; len <<= 1) {
        for (int start = 0; start < 256; start += len * 2) {
            int z = zetas[k--];
            for (int j = start; j < start + len; ++j) {
                int t = a[j];
                int sum = t + a[j + len];
                if (sum >= Q) sum -= Q;
                int diff = a[j + len] - t;
                if (diff < 0) diff += Q;
                a[j] = sum;
                a[j + len] = (z * diff) % Q;
            }
        }
    }
    for (int j = 0; j < 256; ++j) a[j] = (a[j] * 3303) % Q;
}

void basemul_acc(int* r, const int* a, const int* b, const std::array<int, 128>& zetas) {
    for (int i = 0; i < 64; ++i) {
        int z = zetas[static_cast<size_t>(64 + i)];
        int i0 = i * 4;
        int a0 = a[i0], a1 = a[i0 + 1], b0 = b[i0], b1 = b[i0 + 1];
        r[i0] = (r[i0] + (a0 * b0 + ((a1 * b1) % Q) * z) % Q) % Q;
        r[i0 + 1] = (r[i0 + 1] + (a0 * b1 + a1 * b0) % Q) % Q;
        int i1 = i0 + 2;
        int a2 = a[i1], a3 = a[i1 + 1], b2 = b[i1], b3 = b[i1 + 1];
        r[i1] = (r[i1] + (a2 * b2 + ((a3 * b3) % Q) * (Q - z)) % Q) % Q;
        r[i1 + 1] = (r[i1 + 1] + (a2 * b3 + a3 * b2) % Q) % Q;
    }
}

}  // namespace

int main() {
    std::array<int, 128> pow_z{};
    std::array<int, 128> zetas{};
    int cur = 1;
    for (size_t i = 0; i < 128; ++i) {
        pow_z[i] = cur;
        cur = (cur * 17) % Q;
    }
    for (int i = 0; i < 128; ++i) {
        zetas[static_cast<size_t>(i)] = pow_z[static_cast<size_t>(bitrev7(i))];
    }

    std::array<int, K_DIM * K_DIM * 256> mat_a{};
    std::array<int, K_DIM * 256> vec_s{};
    std::array<int, K_DIM * 256> vec_e{};
    std::array<int, K_DIM * 256> vec_t{};

    int64_t rng = 654321987;
    for (size_t i = 0; i < K_DIM * K_DIM * 256; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        mat_a[i] = static_cast<int>((rng >> 8) % Q);
    }

    int64_t coeff_sum = 0;
    int64_t ck = 0;
    for (int rd = 0; rd < ROUNDS; ++rd) {
        for (size_t i = 0; i < K_DIM * 256; ++i) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            vec_s[i] = mod_q(static_cast<int>(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            vec_e[i] = mod_q(static_cast<int>(((rng >> 8) & 3) - ((rng >> 10) & 3)));
            vec_t[i] = 0;
        }
        for (int r = 0; r < K_DIM; ++r) {
            ntt_fwd(vec_s.data() + r * 256, zetas);
        }
        for (int r = 0; r < K_DIM; ++r) {
            for (int c = 0; c < K_DIM; ++c) {
                basemul_acc(vec_t.data() + r * 256,
                            mat_a.data() + (r * K_DIM + c) * 256,
                            vec_s.data() + c * 256,
                            zetas);
            }
            ntt_inv(vec_t.data() + r * 256, zetas);
            for (int i = 0; i < 256; ++i) {
                auto idx = static_cast<size_t>(r * 256 + i);
                vec_t[idx] = (vec_t[idx] + vec_e[idx]) % Q;
            }
        }
        int64_t h = 0;
        for (size_t i = 0; i < K_DIM * 256; ++i) {
            coeff_sum += vec_t[i];
            if ((i & 15) == 0) h = (h * 131 + vec_t[i]) % MOD_V;
        }
        mat_a[static_cast<size_t>((rd * 17) % (K_DIM * K_DIM * 256))] =
            (vec_t[0] + vec_t[255]) % Q;
        ck = (ck * 31 + h) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(coeff_sum),
                static_cast<long long>(ck));
    return 0;
}
