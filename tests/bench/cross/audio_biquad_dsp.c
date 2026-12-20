#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>

int main(void) {
    const int n_frames = 384, frame_len = 1024, n_biquads = 4;
    const double b0[4] = {0.0674552738890719, 0.2928932188134525, 0.1453240415591731, 0.4208077785354328};
    const double b1[4] = {0.1349105477781438, 0.0, -0.2906480831183462, 0.8416155570708656};
    const double b2[4] = {0.0674552738890719, -0.2928932188134525, 0.1453240415591731, 0.4208077785354328};
    const double a1[4] = {-1.1429805025399011, -0.585786437626905, -0.7834512345678901, 0.3695273773512415};
    const double a2[4] = {0.4128015980961886, 0.1715728752538099, 0.3210987654321099, 0.1958157126558319};
    const double fir[16] = {0.012, 0.025, 0.044, 0.068, 0.092, 0.114, 0.130, 0.140, 0.140, 0.130, 0.114, 0.092, 0.068, 0.044, 0.025, 0.012};

    double z1[8] = {0}, z2[8] = {0};
    double hist_l[16] = {0}, hist_r[16] = {0};
    int hpos = 0;
    double buf_l[1024], buf_r[1024];
    int64_t rng = 987654321LL;
    int64_t peak_crossings = 0;
    double rms_sum = 0.0;

    for (int fr = 0; fr < n_frames; fr++) {
        for (int s = 0; s < frame_len; s++) {
            int t1 = ((s * 7 + fr * 13) & 63) - 32;
            int t2 = ((s * 19 + fr * 5) & 127) - 64;
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            double noise = (double)((rng & 255) - 128) / 2048.0;
            buf_l[s] = (double)t1 / 32.0 + (double)t2 / 128.0 + noise;
            buf_r[s] = (double)t2 / 64.0 - (double)t1 / 48.0 - noise;
        }
        double sq_sum = 0.0, prev_l = 0.0;
        for (int s = 0; s < frame_len; s++) {
            double xl = buf_l[s], xr = buf_r[s];
            for (int st = 0; st < n_biquads; st++) {
                double yl = b0[st] * xl + z1[st];
                z1[st] = b1[st] * xl - a1[st] * yl + z2[st];
                z2[st] = b2[st] * xl - a2[st] * yl;
                xl = yl;
                int r_idx = 4 + st;
                double yr = b0[st] * xr + z1[r_idx];
                z1[r_idx] = b1[st] * xr - a1[st] * yr + z2[r_idx];
                z2[r_idx] = b2[st] * xr - a2[st] * yr;
                xr = yr;
            }
            hist_l[hpos] = xl;
            hist_r[hpos] = xr;
            if ((s & 1) == 1) {
                double fl = 0.0, fr_s = 0.0;
                for (int k = 0; k < 16; k++) {
                    int idx = (hpos - k) & 15;
                    double c = fir[k];
                    fl += c * hist_l[idx];
                    fr_s += c * hist_r[idx];
                }
                if ((prev_l <= 0.0005 && fl > 0.0005) || (prev_l >= -0.0005 && fl < -0.0005)) {
                    peak_crossings++;
                }
                prev_l = fl;
                sq_sum += fl * fl + fr_s * fr_s;
            }
            hpos = (hpos + 1) & 15;
        }
        rms_sum += sqrt(sq_sum / (double)frame_len);
    }
    printf("%" PRId64 "\n%" PRId64 "\n", peak_crossings, (int64_t)floor(rms_sum * 10000.0 + 0.5));
    return 0;
}
