#include <math.h>
#include <stdint.h>
#include <stdio.h>

enum { MOD_V = 1000000007, N_TRIS = 1536, MAX_NODES = 4096 };

static double v0x[N_TRIS], v0y[N_TRIS], v0z[N_TRIS];
static double e1x[N_TRIS], e1y[N_TRIS], e1z[N_TRIS];
static double e2x[N_TRIS], e2y[N_TRIS], e2z[N_TRIS];
static double tmin_x[N_TRIS], tmin_y[N_TRIS], tmin_z[N_TRIS];
static double tmax_x[N_TRIS], tmax_y[N_TRIS], tmax_z[N_TRIS];
static double tcx[N_TRIS], tcy[N_TRIS], tcz[N_TRIS];
static int32_t order[N_TRIS];

static double bmin_x[MAX_NODES], bmin_y[MAX_NODES], bmin_z[MAX_NODES];
static double bmax_x[MAX_NODES], bmax_y[MAX_NODES], bmax_z[MAX_NODES];
static int32_t n_left[MAX_NODES], n_right[MAX_NODES], n_start[MAX_NODES], n_count[MAX_NODES];
static int32_t node_cnt = 0;

static int64_t g_rng = 98765431;
static double next_f(void) {
    g_rng = (g_rng * 1103515245LL + 12345LL) & 2147483647LL;
    return (double)((g_rng >> 7) & 65535) / 65536.0;
}

static int32_t build_node(int32_t start, int32_t count) {
    int32_t nid = node_cnt++;
    double x0 = 1e30, y0 = 1e30, z0 = 1e30;
    double x1 = -1e30, y1 = -1e30, z1 = -1e30;
    double cx0 = 1e30, cy0 = 1e30, cz0 = 1e30;
    double cx1 = -1e30, cy1 = -1e30, cz1 = -1e30;

    for (int32_t i = start; i < start + count; i++) {
        int32_t t = order[i];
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

    bmin_x[nid] = x0; bmin_y[nid] = y0; bmin_z[nid] = z0;
    bmax_x[nid] = x1; bmax_y[nid] = y1; bmax_z[nid] = z1;

    if (count <= 4) {
        n_left[nid] = -1; n_right[nid] = -1;
        n_start[nid] = start; n_count[nid] = count;
        return nid;
    }

    double ex = cx1 - cx0, ey = cy1 - cy0, ez = cz1 - cz0;
    int32_t axis = 0;
    if (ey > ex && ey >= ez) axis = 1;
    else if (ez > ex && ez > ey) axis = 2;
    double mid = axis == 0 ? 0.5 * (cx0 + cx1) : (axis == 1 ? 0.5 * (cy0 + cy1) : 0.5 * (cz0 + cz1));

    int32_t i = start, j = start + count - 1;
    while (i <= j) {
        int32_t t = order[i];
        double cval = axis == 0 ? tcx[t] : (axis == 1 ? tcy[t] : tcz[t]);
        if (cval < mid) {
            i += 1;
        } else {
            int32_t tmp = order[i];
            order[i] = order[j];
            order[j] = tmp;
            j -= 1;
        }
    }
    int32_t left_cnt = i - start;
    if (left_cnt == 0 || left_cnt == count) left_cnt = count / 2;
    n_start[nid] = 0; n_count[nid] = 0;
    n_left[nid] = build_node(start, left_cnt);
    n_right[nid] = build_node(start + left_cnt, count - left_cnt);
    return nid;
}

int main(void) {
    int32_t idx = 0;
    for (int32_t cl = 0; cl < 24; cl++) {
        double gx = (double)(cl % 4) - 1.5;
        double gy = (double)((cl / 4) % 3) - 1.0;
        double gz = (double)(cl / 12) - 0.5;
        double cx = gx * 4.4 + (next_f() - 0.5) * 1.1;
        double cy = gy * 4.2 + (next_f() - 0.5) * 1.1;
        double cz = gz * 6.5 + (next_f() - 0.5) * 1.4;
        for (int32_t k = 0; k < 64; k++) {
            double ax = cx + (next_f() - 0.5) * 3.8;
            double ay = cy + (next_f() - 0.5) * 3.6;
            double az = cz + (next_f() - 0.5) * 3.8;
            double bx = ax + (next_f() - 0.5) * 2.2 + 0.30;
            double by = ay + (next_f() - 0.5) * 2.2 - 0.22;
            double bz = az + (next_f() - 0.5) * 2.0 + 0.18;
            double dx = ax + (next_f() - 0.5) * 2.2 - 0.18;
            double dy = ay + (next_f() - 0.5) * 2.2 + 0.34;
            double dz = az + (next_f() - 0.5) * 2.0 - 0.26;
            v0x[idx] = ax; v0y[idx] = ay; v0z[idx] = az;
            e1x[idx] = bx - ax; e1y[idx] = by - ay; e1z[idx] = bz - az;
            e2x[idx] = dx - ax; e2y[idx] = dy - ay; e2z[idx] = dz - az;
            double mnx = ax < bx ? ax : bx; if (dx < mnx) mnx = dx;
            double mxx = ax > bx ? ax : bx; if (dx > mxx) mxx = dx;
            double mny = ay < by ? ay : by; if (dy < mny) mny = dy;
            double mxy = ay > by ? ay : by; if (dy > mxy) mxy = dy;
            double mnz = az < bz ? az : bz; if (dz < mnz) mnz = dz;
            double mxz = az > bz ? az : bz; if (dz > mxz) mxz = dz;
            tmin_x[idx] = mnx; tmax_x[idx] = mxx;
            tmin_y[idx] = mny; tmax_y[idx] = mxy;
            tmin_z[idx] = mnz; tmax_z[idx] = mxz;
            tcx[idx] = (ax + bx + dx) * (1.0 / 3.0);
            tcy[idx] = (ay + by + dy) * (1.0 / 3.0);
            tcz[idx] = (az + bz + dz) * (1.0 / 3.0);
            order[idx] = idx;
            idx += 1;
        }
    }

    int32_t root = build_node(0, N_TRIS);

    const double ox = 0.137, oy = 0.271, oz = -24.113;
    int64_t hits = 0, ck = 0;
    int32_t stack[64];

    for (int32_t py = 0; py < 200; py++) {
        double vy = ((double)py - 99.5) * 0.082 + 0.0013;
        for (int32_t px = 0; px < 200; px++) {
            double vx = ((double)px - 99.5) * 0.088 + 0.0017;
            double vz = 24.0;
            double inv_len = 1.0 / sqrt(vx * vx + vy * vy + vz * vz);
            double dx = vx * inv_len, dy = vy * inv_len, dz = vz * inv_len;
            double idx_x = 1.0 / dx, idx_y = 1.0 / dy, idx_z = 1.0 / dz;

            double best_t = 1e30;
            int32_t best_tri = -1;
            int32_t sp = 1;
            stack[0] = root;
            while (sp > 0) {
                int32_t nd = stack[--sp];
                double tx1 = (bmin_x[nd] - ox) * idx_x;
                double tx2 = (bmax_x[nd] - ox) * idx_x;
                double tmin = tx1 < tx2 ? tx1 : tx2;
                double tmax = tx1 < tx2 ? tx2 : tx1;
                double ty1 = (bmin_y[nd] - oy) * idx_y;
                double ty2 = (bmax_y[nd] - oy) * idx_y;
                if (ty1 < ty2) { if (ty1 > tmin) tmin = ty1; if (ty2 < tmax) tmax = ty2; }
                else { if (ty2 > tmin) tmin = ty2; if (ty1 < tmax) tmax = ty1; }
                double tz1 = (bmin_z[nd] - oz) * idx_z;
                double tz2 = (bmax_z[nd] - oz) * idx_z;
                if (tz1 < tz2) { if (tz1 > tmin) tmin = tz1; if (tz2 < tmax) tmax = tz2; }
                else { if (tz2 > tmin) tmin = tz2; if (tz1 < tmax) tmax = tz1; }
                if (tmax < 0.0 || tmin > tmax || tmin >= best_t) continue;
                int32_t cnt = n_count[nd];
                if (cnt > 0) {
                    int32_t st = n_start[nd];
                    for (int32_t ii = st; ii < st + cnt; ii++) {
                        int32_t ti = order[ii];
                        double px_v = dy * e2z[ti] - dz * e2y[ti];
                        double py_v = dz * e2x[ti] - dx * e2z[ti];
                        double pz_v = dx * e2y[ti] - dy * e2x[ti];
                        double det = e1x[ti] * px_v + e1y[ti] * py_v + e1z[ti] * pz_v;
                        if (det > -1e-9 && det < 1e-9) continue;
                        double inv_det = 1.0 / det;
                        double tvx = ox - v0x[ti], tvy = oy - v0y[ti], tvz = oz - v0z[ti];
                        double u = (tvx * px_v + tvy * py_v + tvz * pz_v) * inv_det;
                        if (u < 0.0 || u > 1.0) continue;
                        double qx = tvy * e1z[ti] - tvz * e1y[ti];
                        double qy = tvz * e1x[ti] - tvx * e1z[ti];
                        double qz = tvx * e1y[ti] - tvy * e1x[ti];
                        double v = (dx * qx + dy * qy + dz * qz) * inv_det;
                        if (v < 0.0 || u + v > 1.0) continue;
                        double t = (e2x[ti] * qx + e2y[ti] * qy + e2z[ti] * qz) * inv_det;
                        if (t > 1e-5 && t < best_t) {
                            best_t = t;
                            best_tri = ti;
                        }
                    }
                } else {
                    stack[sp++] = n_right[nd];
                    stack[sp++] = n_left[nd];
                }
            }
            if (best_tri >= 0) {
                hits += 1;
                int64_t tq = (int64_t)floor(best_t * 100.0);
                ck = (ck * 31 + (int64_t)best_tri * 13 + tq) % MOD_V;
            }
        }
    }

    printf("%lld\n%lld\n", (long long)hits, (long long)ck);
    return 0;
}
