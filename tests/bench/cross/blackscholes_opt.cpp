#include <cmath>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int N_OPTS = 250000;
constexpr double LN2 = 0.6931471805599453;

double exp_poly(double x_in) {
    bool neg = x_in < 0.0;
    double x = neg ? -x_in : x_in;
    int k = 0;
    while (x > 0.35) {
        x -= LN2;
        ++k;
    }
    double p = 1.0 + x * (1.0 + x * (0.5 + x * ((1.0 / 6.0) + x * ((1.0 / 24.0) +
               x * ((1.0 / 120.0) + x * ((1.0 / 720.0) + x * ((1.0 / 5040.0) +
               x * (1.0 / 40320.0))))))));
    for (int i = 0; i < k; ++i) p *= 2.0;
    return neg ? 1.0 / p : p;
}

double ln_poly(double x_in) {
    double x = x_in;
    int k = 0;
    while (x > 1.4142135623730951) {
        x *= 0.5;
        ++k;
    }
    while (x < 0.7071067811865475) {
        x *= 2.0;
        --k;
    }
    double u = (x - 1.0) / (x + 1.0);
    double u2 = u * u;
    double s = 1.0 + u2 * ((1.0 / 3.0) + u2 * ((1.0 / 5.0) + u2 * ((1.0 / 7.0) +
               u2 * ((1.0 / 9.0) + u2 * ((1.0 / 11.0) + u2 * (1.0 / 13.0))))));
    return 2.0 * u * s + static_cast<double>(k) * LN2;
}

double cndf(double x_in) {
    constexpr double inv_sqrt2pi = 0.3989422804014327;
    double ax = std::fabs(x_in);
    double k = 1.0 / (1.0 + 0.2316419 * ax);
    double poly = k * (0.319381530 + k * (-0.356563782 + k * (1.781477937 +
                  k * (-1.821255978 + k * 1.330274429))));
    double pdf = inv_sqrt2pi * exp_poly(-0.5 * ax * ax);
    double w = 1.0 - pdf * poly;
    return (x_in < 0.0) ? (1.0 - w) : w;
}

}  // namespace

int main() {
    double call_sum = 0.0;
    double put_sum = 0.0;
    int64_t rng = 987654321;

    for (int i = 0; i < N_OPTS; ++i) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        double s = 40.0 + static_cast<double>(rng % 8000) * 0.01;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        double k_strike = 40.0 + static_cast<double>(rng % 8000) * 0.01;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        double t_mat = 0.25 + static_cast<double>(rng % 400) * 0.005;
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        double vol = 0.12 + static_cast<double>(rng % 400) * 0.001;
        constexpr double rate = 0.05;

        double vol_sqrt_t = vol * std::sqrt(t_mat);
        double d1 = (ln_poly(s / k_strike) + (rate + 0.5 * vol * vol) * t_mat) / vol_sqrt_t;
        double d2 = d1 - vol_sqrt_t;
        double disc = exp_poly(-rate * t_mat);

        double n_d1 = cndf(d1);
        double n_d2 = cndf(d2);
        call_sum += s * n_d1 - k_strike * disc * n_d2;
        put_sum += k_strike * disc * (1.0 - n_d2) - s * (1.0 - n_d1);
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(std::floor(call_sum * 0.01 + 0.5)),
                static_cast<long long>(std::floor(put_sum * 0.01 + 0.5)));
    return 0;
}
