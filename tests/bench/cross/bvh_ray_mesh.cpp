#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int32_t N_TRIS = 1536;
constexpr int32_t MAX_NODES = 4096;

struct BVHScene {
    std::vector<double> v0x, v0y, v0z;
    std::vector<double> e1x, e1y, e1z;
    std::vector<double> e2x, e2y, e2z;
    std::vector<double> tmin_x, tmin_y, tmin_z;
    std::vector<double> tmax_x, tmax_y, tmax_z;
    std::vector<double> tcx, tcy, tcz;
    std::vector<int32_t> order;

    std::vector<double> bmin_x, bmin_y, bmin_z;
    std::vector<double> bmax_x, bmax_y, bmax_z;
    std::vector<int32_t> n_left, n_right, n_start, n_count;
    int32_t node_cnt = 0;

    BVHScene()
        : v0x(N_TRIS), v0y(N_TRIS), v0z(N_TRIS),
          e1x(N_TRIS), e1y(N_TRIS), e1z(N_TRIS),
          e2x(N_TRIS), e2y(N_TRIS), e2z(N_TRIS),
          tmin_x(N_TRIS), tmin_y(N_TRIS), tmin_z(N_TRIS),
          tmax_x(N_TRIS), tmax_y(N_TRIS), tmax_z(N_TRIS),
          tcx(N_TRIS), tcy(N_TRIS), tcz(N_TRIS),
          order(N_TRIS),
          bmin_x(MAX_NODES), bmin_y(MAX_NODES), bmin_z(MAX_NODES),
          bmax_x(MAX_NODES), bmax_y(MAX_NODES), bmax_z(MAX_NODES),
          n_left(MAX_NODES), n_right(MAX_NODES),
          n_start(MAX_NODES), n_count(MAX_NODES) {}

    int32_t build_node(int32_t start, int32_t count) {
        int32_t nid = node_cnt++;
        auto unid = static_cast<size_t>(nid);
        double x0 = 1e30, y0 = 1e30, z0 = 1e30;
        double x1 = -1e30, y1 = -1e30, z1 = -1e30;
        double cx0 = 1e30, cy0 = 1e30, cz0 = 1e30;
        double cx1 = -1e30, cy1 = -1e30, cz1 = -1e30;

        for (int32_t i = start; i < start + count; ++i) {
            auto t = static_cast<size_t>(order[static_cast<size_t>(i)]);
            if (tmin_x[t] < x0) x0 = tmin_x[t];
            if (tmin_y[t] < y0) y0 = tmin_y[t];
            if (tmin_z[t] < z0) z0 = tmin_z[t];
            if (tmax_x[t] > x1) x1 = tmax_x[t];
            if (tmax_y[t] > y1) y1 = tmax_y[t];
            if (tmax_z[t] > z1) z1 = tmax_z[t];
            if (tcx[t] < cx0) cx0 = tcx[t];
            if (tcy[t] < cy0) cy0 = tcy[t];
            if (tcz[t] < cz0) cz0 = tcz[t];
            if (tcx[t] > cx1) cx1 = tcx[t];
            if (tcy[t] > cy1) cy1 = tcy[t];
            if (tcz[t] > cz1) cz1 = tcz[t];
        }

        bmin_x[unid] = x0; bmin_y[unid] = y0; bmin_z[unid] = z0;
        bmax_x[unid] = x1; bmax_y[unid] = y1; bmax_z[unid] = z1;

        if (count <= 4) {
            n_left[unid] = -1;
            n_right[unid] = -1;
            n_start[unid] = start;
            n_count[unid] = count;
            return nid;
        }

        double ex = cx1 - cx0;
        double ey = cy1 - cy0;
        double ez = cz1 - cz0;
        int32_t axis = 0;
        if (ey > ex && ey >= ez) axis = 1;
        else if (ez > ex && ez > ey) axis = 2;
        double mid = (axis == 0) ? 0.5 * (cx0 + cx1)
                                 : (axis == 1 ? 0.5 * (cy0 + cy1) : 0.5 * (cz0 + cz1));

        int32_t i = start;
        int32_t j = start + count - 1;
        while (i <= j) {
            auto ui = static_cast<size_t>(i);
            auto t = static_cast<size_t>(order[ui]);
            double cval = (axis == 0) ? tcx[t] : (axis == 1 ? tcy[t] : tcz[t]);
            if (cval < mid) {
                i += 1;
            } else {
                std::swap(order[ui], order[static_cast<size_t>(j)]);
                j -= 1;
            }
        }
        int32_t left_cnt = i - start;
        if (left_cnt == 0 || left_cnt == count) left_cnt = count / 2;
        n_start[unid] = 0;
        n_count[unid] = 0;
        n_left[unid] = build_node(start, left_cnt);
        n_right[unid] = build_node(start + left_cnt, count - left_cnt);
        return nid;
    }
};

}  // namespace

int main() {
    BVHScene bvh;
    int64_t g_rng = 98765431;
    auto next_f = [&]() -> double {
        g_rng = (g_rng * 1103515245LL + 12345LL) & 2147483647LL;
        return static_cast<double>((g_rng >> 7) & 65535) / 65536.0;
    };

    int32_t idx = 0;
    for (int32_t cl = 0; cl < 24; ++cl) {
        double gx = static_cast<double>(cl % 4) - 1.5;
        double gy = static_cast<double>((cl / 4) % 3) - 1.0;
        double gz = static_cast<double>(cl / 12) - 0.5;
        double cx = gx * 4.4 + (next_f() - 0.5) * 1.1;
        double cy = gy * 4.2 + (next_f() - 0.5) * 1.1;
        double cz = gz * 6.5 + (next_f() - 0.5) * 1.4;
        for (int32_t k = 0; k < 64; ++k) {
            double ax = cx + (next_f() - 0.5) * 3.8;
            double ay = cy + (next_f() - 0.5) * 3.6;
            double az = cz + (next_f() - 0.5) * 3.8;
            double bx = ax + (next_f() - 0.5) * 2.2 + 0.30;
            double by = ay + (next_f() - 0.5) * 2.2 - 0.22;
            double bz = az + (next_f() - 0.5) * 2.0 + 0.18;
            double dx = ax + (next_f() - 0.5) * 2.2 - 0.18;
            double dy = ay + (next_f() - 0.5) * 2.2 + 0.34;
            double dz = az + (next_f() - 0.5) * 2.0 - 0.26;
            auto uidx = static_cast<size_t>(idx);
            bvh.v0x[uidx] = ax; bvh.v0y[uidx] = ay; bvh.v0z[uidx] = az;
            bvh.e1x[uidx] = bx - ax; bvh.e1y[uidx] = by - ay; bvh.e1z[uidx] = bz - az;
            bvh.e2x[uidx] = dx - ax; bvh.e2y[uidx] = dy - ay; bvh.e2z[uidx] = dz - az;
            bvh.tmin_x[uidx] = std::min({ax, bx, dx});
            bvh.tmax_x[uidx] = std::max({ax, bx, dx});
            bvh.tmin_y[uidx] = std::min({ay, by, dy});
            bvh.tmax_y[uidx] = std::max({ay, by, dy});
            bvh.tmin_z[uidx] = std::min({az, bz, dz});
            bvh.tmax_z[uidx] = std::max({az, bz, dz});
            bvh.tcx[uidx] = (ax + bx + dx) * (1.0 / 3.0);
            bvh.tcy[uidx] = (ay + by + dy) * (1.0 / 3.0);
            bvh.tcz[uidx] = (az + bz + dz) * (1.0 / 3.0);
            bvh.order[uidx] = idx;
            idx += 1;
        }
    }

    int32_t root = bvh.build_node(0, N_TRIS);

    constexpr double ox = 0.137;
    constexpr double oy = 0.271;
    constexpr double oz = -24.113;
    int64_t hits = 0;
    int64_t ck = 0;
    std::array<int32_t, 64> stack{};

    for (int32_t py = 0; py < 200; ++py) {
        double vy = (static_cast<double>(py) - 99.5) * 0.082 + 0.0013;
        for (int32_t px = 0; px < 200; ++px) {
            double vx = (static_cast<double>(px) - 99.5) * 0.088 + 0.0017;
            double vz = 24.0;
            double inv_len = 1.0 / std::sqrt(vx * vx + vy * vy + vz * vz);
            double dx = vx * inv_len;
            double dy = vy * inv_len;
            double dz = vz * inv_len;
            double idx_x = 1.0 / dx;
            double idx_y = 1.0 / dy;
            double idx_z = 1.0 / dz;

            double best_t = 1e30;
            int32_t best_tri = -1;
            int32_t sp = 1;
            stack[0] = root;
            while (sp > 0) {
                int32_t nd = stack[static_cast<size_t>(--sp)];
                auto und = static_cast<size_t>(nd);
                double tx1 = (bvh.bmin_x[und] - ox) * idx_x;
                double tx2 = (bvh.bmax_x[und] - ox) * idx_x;
                double tmin = tx1 < tx2 ? tx1 : tx2;
                double tmax = tx1 < tx2 ? tx2 : tx1;
                double ty1 = (bvh.bmin_y[und] - oy) * idx_y;
                double ty2 = (bvh.bmax_y[und] - oy) * idx_y;
                if (ty1 < ty2) {
                    if (ty1 > tmin) tmin = ty1;
                    if (ty2 < tmax) tmax = ty2;
                } else {
                    if (ty2 > tmin) tmin = ty2;
                    if (ty1 < tmax) tmax = ty1;
                }
                double tz1 = (bvh.bmin_z[und] - oz) * idx_z;
                double tz2 = (bvh.bmax_z[und] - oz) * idx_z;
                if (tz1 < tz2) {
                    if (tz1 > tmin) tmin = tz1;
                    if (tz2 < tmax) tmax = tz2;
                } else {
                    if (tz2 > tmin) tmin = tz2;
                    if (tz1 < tmax) tmax = tz1;
                }
                if (tmax < 0.0 || tmin > tmax || tmin >= best_t) continue;
                int32_t cnt = bvh.n_count[und];
                if (cnt > 0) {
                    int32_t st = bvh.n_start[und];
                    for (int32_t ii = st; ii < st + cnt; ++ii) {
                        int32_t ti = bvh.order[static_cast<size_t>(ii)];
                        auto uti = static_cast<size_t>(ti);
                        double px_v = dy * bvh.e2z[uti] - dz * bvh.e2y[uti];
                        double py_v = dz * bvh.e2x[uti] - dx * bvh.e2z[uti];
                        double pz_v = dx * bvh.e2y[uti] - dy * bvh.e2x[uti];
                        double det = bvh.e1x[uti] * px_v + bvh.e1y[uti] * py_v + bvh.e1z[uti] * pz_v;
                        if (det > -1e-9 && det < 1e-9) continue;
                        double inv_det = 1.0 / det;
                        double tvx = ox - bvh.v0x[uti];
                        double tvy = oy - bvh.v0y[uti];
                        double tvz = oz - bvh.v0z[uti];
                        double u = (tvx * px_v + tvy * py_v + tvz * pz_v) * inv_det;
                        if (u < 0.0 || u > 1.0) continue;
                        double qx = tvy * bvh.e1z[uti] - tvz * bvh.e1y[uti];
                        double qy = tvz * bvh.e1x[uti] - tvx * bvh.e1z[uti];
                        double qz = tvx * bvh.e1y[uti] - tvy * bvh.e1x[uti];
                        double v = (dx * qx + dy * qy + dz * qz) * inv_det;
                        if (v < 0.0 || u + v > 1.0) continue;
                        double t = (bvh.e2x[uti] * qx + bvh.e2y[uti] * qy + bvh.e2z[uti] * qz) * inv_det;
                        if (t > 1e-5 && t < best_t) {
                            best_t = t;
                            best_tri = ti;
                        }
                    }
                } else {
                    stack[static_cast<size_t>(sp++)] = bvh.n_right[und];
                    stack[static_cast<size_t>(sp++)] = bvh.n_left[und];
                }
            }
            if (best_tri >= 0) {
                hits += 1;
                int64_t tq = static_cast<int64_t>(std::floor(best_t * 100.0));
                ck = (ck * 31 + static_cast<int64_t>(best_tri) * 13 + tq) % MOD_V;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(hits),
                static_cast<long long>(ck));
    return 0;
}
