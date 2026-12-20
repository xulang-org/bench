#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>

struct SciRandom {
    std::array<int64_t, 17> m{};
    int idx_i = 4;
    int idx_j = 16;

    explicit SciRandom(int64_t seed) {
        constexpr int64_t m1 = 2147483647;
        constexpr int64_t m2 = 65536;
        int64_t jseed = seed < 0 ? -seed : seed;
        if (jseed > m1) jseed = m1;
        if ((jseed % 2) == 0) jseed--;
        constexpr int64_t k0 = 9069 % m2;
        constexpr int64_t k1 = 9069 / m2;
        int64_t j0 = jseed % m2;
        int64_t j1 = jseed / m2;
        for (int iloop = 0; iloop < 17; iloop++) {
            jseed = j0 * k0;
            j1 = (jseed / m2 + j0 * k1 + j1 * k0) % (m2 / 2);
            j0 = jseed % m2;
            m[iloop] = j0 + m2 * j1;
        }
    }

    double next_double() {
        constexpr int64_t m1 = 2147483647;
        constexpr double dm1 = 1.0 / 2147483647.0;
        int64_t k = m[idx_i] - m[idx_j];
        if (k < 0) k += m1;
        m[idx_j] = k;
        idx_i = (idx_i == 0) ? 16 : (idx_i - 1);
        idx_j = (idx_j == 0) ? 16 : (idx_j - 1);
        return dm1 * static_cast<double>(k);
    }
};

static void fft_bitreverse(std::array<double, 2048>& data, int n) {
    int j = 0;
    for (int i = 0; i < n - 1; i++) {
        if (i < j) {
            int ii = 2 * i;
            int jj = 2 * j;
            std::swap(data[ii], data[jj]);
            std::swap(data[ii + 1], data[jj + 1]);
        }
        int k = n >> 1;
        while (k <= j) {
            j -= k;
            k >>= 1;
        }
        j += k;
    }
}

static void fft_transform(std::array<double, 2048>& data, int n, double direction) {
    constexpr double pi = 3.14159265358979323846;
    fft_bitreverse(data, n);
    int dual = 1;
    for (int bit = 0; bit < 10; bit++) {
        double w_real = 1.0;
        double w_imag = 0.0;
        double theta = 2.0 * direction * pi / (2.0 * static_cast<double>(dual));
        double s = std::sin(theta);
        double t = std::sin(theta * 0.5);
        double s2 = 2.0 * t * t;

        for (int b = 0; b < n; b += 2 * dual) {
            int i = 2 * b;
            int j = 2 * (b + dual);
            double wd_real = data[j];
            double wd_imag = data[j + 1];
            data[j] = data[i] - wd_real;
            data[j + 1] = data[i + 1] - wd_imag;
            data[i] += wd_real;
            data[i + 1] += wd_imag;
        }

        for (int a = 1; a < dual; a++) {
            double tmp_real = w_real - s * w_imag - s2 * w_real;
            double tmp_imag = w_imag + s * w_real - s2 * w_imag;
            w_real = tmp_real;
            w_imag = tmp_imag;
            for (int b = 0; b < n; b += 2 * dual) {
                int i = 2 * (b + a);
                int j = 2 * (b + a + dual);
                double z1_real = data[j];
                double z1_imag = data[j + 1];
                double wd_real = w_real * z1_real - w_imag * z1_imag;
                double wd_imag = w_real * z1_imag + w_imag * z1_real;
                data[j] = data[i] - wd_real;
                data[j + 1] = data[i + 1] - wd_imag;
                data[i] += wd_real;
                data[i + 1] += wd_imag;
            }
        }
        dual *= 2;
    }
}

int main() {
    constexpr int n = 1024;
    SciRandom rng(101010);
    std::array<double, 2048> orig{};
    std::array<double, 2048> data{};
    for (int i = 0; i < 2 * n; i++) {
        orig[i] = rng.next_double();
    }

    constexpr double norm = 1.0 / static_cast<double>(n);
    double acc = 0.0;
    for (int rep = 0; rep < 200; rep++) {
        data = orig;
        fft_transform(data, n, -1.0);
        acc += std::abs(data[0]) + std::abs(data[1]) + std::abs(data[2 * ((rep * 7) % 512)]);
        fft_transform(data, n, 1.0);
        for (int i = 0; i < 2 * n; i++) {
            data[i] *= norm;
        }
        acc += std::abs(data[2 * ((rep * 13) % 512)]);
    }
    std::printf("%lld\n", static_cast<long long>(std::floor(acc * 10.0 + 0.5)));
    return 0;
}
