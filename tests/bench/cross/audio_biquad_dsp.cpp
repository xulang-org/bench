#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>

int main() {
    constexpr int n_frames = 384;
    constexpr int frame_len = 1024;
    constexpr int n_biquads = 4;

    constexpr std::array<double, 4> b0 = {
        0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328
    };
    constexpr std::array<double, 4> b1 = {
        0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656
    };
    constexpr std::array<double, 4> b2 = {
        0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328
    };
    constexpr std::array<double, 4> a1 = {
        -1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415
    };
    constexpr std::array<double, 4> a2 = {
        0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319
    };
    constexpr std::array<double, 16> fir = {
        0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140,
        0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012
    };

    std::array<double, 8> z1{};
    std::array<double, 8> z2{};
    std::array<double, 16> hist_l{};
    std::array<double, 16> hist_r{};
    int hpos = 0;
    std::array<double, 1024> buf_l{};
    std::array<double, 1024> buf_r{};

    uint64_t rng = 987654321ULL;
    int64_t peak_crossings = 0;
    double rms_sum = 0.0;

    for (int fr = 0; fr < n_frames; ++fr) {
        for (int s = 0; s < frame_len; ++s) {
            int t1 = ((s * 7 + fr * 13) & 63) - 32;
            int t2 = ((s * 19 + fr * 5) & 127) - 64;
            rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
            double noise = static_cast<double>(static_cast<int64_t>(rng & 255ULL) - 128) / 2048.0;
            buf_l[static_cast<size_t>(s)] = static_cast<double>(t1) / 32.0 + static_cast<double>(t2) / 128.0 + noise;
            buf_r[static_cast<size_t>(s)] = static_cast<double>(t2) / 64.0 - static_cast<double>(t1) / 48.0 - noise;
        }

        double sq_sum = 0.0;
        double prev_l = 0.0;
        for (int s = 0; s < frame_len; ++s) {
            double xl = buf_l[static_cast<size_t>(s)];
            double xr = buf_r[static_cast<size_t>(s)];
            for (int st = 0; st < n_biquads; ++st) {
                size_t l_idx = static_cast<size_t>(st);
                double yl = b0[l_idx] * xl + z1[l_idx];
                z1[l_idx] = b1[l_idx] * xl - a1[l_idx] * yl + z2[l_idx];
                z2[l_idx] = b2[l_idx] * xl - a2[l_idx] * yl;
                xl = yl;

                size_t r_idx = static_cast<size_t>(4 + st);
                double yr = b0[l_idx] * xr + z1[r_idx];
                z1[r_idx] = b1[l_idx] * xr - a1[l_idx] * yr + z2[r_idx];
                z2[r_idx] = b2[l_idx] * xr - a2[l_idx] * yr;
                xr = yr;
            }
            hist_l[static_cast<size_t>(hpos)] = xl;
            hist_r[static_cast<size_t>(hpos)] = xr;
            if ((s & 1) == 1) {
                double fl = 0.0;
                double fr_s = 0.0;
                for (int k = 0; k < 16; ++k) {
                    size_t idx = static_cast<size_t>((hpos - k) & 15);
                    double c = fir[static_cast<size_t>(k)];
                    fl += c * hist_l[idx];
                    fr_s += c * hist_r[idx];
                }
                if ((prev_l <= 0.0005 && fl > 0.0005) || (prev_l >= -0.0005 && fl < -0.0005)) {
                    ++peak_crossings;
                }
                prev_l = fl;
                sq_sum += fl * fl + fr_s * fr_s;
            }
            hpos = (hpos + 1) & 15;
        }
        rms_sum += std::sqrt(sq_sum / static_cast<double>(frame_len));
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(peak_crossings),
                static_cast<long long>(static_cast<int64_t>(std::floor(rms_sum * 10000.0 + 0.5))));
    return 0;
}
