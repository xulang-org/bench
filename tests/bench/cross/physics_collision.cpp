#include <array>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

int64_t isqrt64(int64_t n) {
    if (n <= 0) return 0;
    int64_t x = n;
    int64_t y = (x + 1) >> 1;
    while (y < x) {
        x = y;
        y = (x + n / x) >> 1;
    }
    return x;
}

int64_t sdiv(int64_t num, int64_t den) {
    if (num >= 0) return num / den;
    return -((-num) / den);
}

}  // namespace

int main() {
    constexpr int n = 512;
    constexpr int64_t arena = 65536LL;
    uint64_t rng = 62626262ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    std::array<int64_t, 512> px{}, py{}, vx{}, vy{}, rad{};
    std::array<int, 512> nxt_b{};
    nxt_b.fill(-1);

    for (int i = 0; i < n; i++) {
        int64_t row = i / 32;
        int64_t col = i % 32;
        px[i] = 1024LL + col * 2000LL + (next_rng() % 200LL);
        py[i] = 1024LL + row * 4000LL + (next_rng() % 200LL);
        vx[i] = (next_rng() % 321LL) - 160LL;
        vy[i] = (next_rng() % 321LL) - 160LL;
        rad[i] = 384LL + (next_rng() % 257LL);
    }

    std::array<int, 256> head{};
    int64_t collisions = 0;

    for (int step = 0; step < 500; step++) {
        head.fill(-1);
        for (int i = 0; i < n; i++) {
            int64_t x = px[i] + vx[i];
            int64_t y = py[i] + vy[i];
            int64_t r = rad[i];
            if (x < r) {
                x = r;
                vx[i] = -vx[i];
            } else if (x > arena - r) {
                x = arena - r;
                vx[i] = -vx[i];
            }
            if (y < r) {
                y = r;
                vy[i] = -vy[i];
            } else if (y > arena - r) {
                y = arena - r;
                vy[i] = -vy[i];
            }
            px[i] = x;
            py[i] = y;
            int cx = static_cast<int>(x >> 12);
            int cy = static_cast<int>(y >> 12);
            if (cx > 15) cx = 15;
            if (cy > 15) cy = 15;
            int cell = (cy << 4) | cx;
            nxt_b[i] = head[cell];
            head[cell] = i;
        }

        for (int i = 0; i < n; i++) {
            int cx = static_cast<int>(px[i] >> 12);
            int cy = static_cast<int>(py[i] >> 12);
            if (cx > 15) cx = 15;
            if (cy > 15) cy = 15;
            int y0 = (cy > 0) ? (cy - 1) : 0;
            int y1 = (cy < 15) ? (cy + 1) : 15;
            int x0 = (cx > 0) ? (cx - 1) : 0;
            int x1 = (cx < 15) ? (cx + 1) : 15;
            for (int ny = y0; ny <= y1; ny++) {
                for (int nx = x0; nx <= x1; nx++) {
                    int j = head[(ny << 4) | nx];
                    while (j != -1) {
                        if (j > i) {
                            int64_t dx = px[j] - px[i];
                            int64_t dy = py[j] - py[i];
                            int64_t rsum = rad[i] + rad[j];
                            int64_t dist2 = dx * dx + dy * dy;
                            if (dist2 < rsum * rsum && dist2 > 0) {
                                collisions++;
                                int64_t dist = isqrt64(dist2);
                                if (dist < 1) dist = 1;
                                int64_t half = (rsum - dist + 1) >> 1;
                                int64_t sx = sdiv(dx * half, dist);
                                int64_t sy = sdiv(dy * half, dist);
                                px[i] -= sx;
                                py[i] -= sy;
                                px[j] += sx;
                                py[j] += sy;
                                int64_t vn = (vx[j] - vx[i]) * dx + (vy[j] - vy[i]) * dy;
                                if (vn < 0) {
                                    int64_t ix = sdiv(vn * dx, dist2);
                                    int64_t iy = sdiv(vn * dy, dist2);
                                    vx[i] += ix;
                                    vy[i] += iy;
                                    vx[j] -= ix;
                                    vy[j] -= iy;
                                }
                            }
                        }
                        j = nxt_b[j];
                    }
                }
            }
        }
    }

    int64_t ck = 0;
    for (int i = 0; i < n; i++) {
        int64_t v = (px[i] + 100000LL) * 7LL + (py[i] + 100000LL) * 13LL
            + (vx[i] + 100000LL) * 17LL + (vy[i] + 100000LL);
        ck = (ck * 31LL + (v % MOD_V)) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(collisions), static_cast<long long>(ck));
    return 0;
}
