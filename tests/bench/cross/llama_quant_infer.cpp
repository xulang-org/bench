#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

double poly_exp(double x) {
    double cx = x;
    if (cx < -20.0) cx = -20.0;
    if (cx > 0.0) cx = 0.0;
    constexpr double ln2 = 0.6931471805599453;
    constexpr double inv_ln2 = 1.4426950408889634;
    int64_t k = static_cast<int64_t>(std::floor(cx * inv_ln2 + 0.5));
    double r = cx - static_cast<double>(k) * ln2;
    double p = 1.0 / 5040.0;
    p = 1.0 / 720.0 + r * p;
    p = 1.0 / 120.0 + r * p;
    p = 1.0 / 24.0 + r * p;
    p = 1.0 / 6.0 + r * p;
    p = 0.5 + r * p;
    p = 1.0 + r * p;
    p = 1.0 + r * p;
    while (k < 0) {
        p *= 0.5;
        ++k;
    }
    return p;
}

double poly_sin(double angle) {
    constexpr double two_pi = 6.283185307179586;
    constexpr double pi = 3.141592653589793;
    constexpr double half_pi = 1.5707963267948966;
    double x = angle - two_pi * std::floor(angle / two_pi);
    if (x > pi) x -= two_pi;
    if (x > half_pi) x = pi - x;
    else if (x < -half_pi) x = -pi - x;
    double x2 = x * x;
    return x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))));
}

double poly_cos(double angle) {
    return poly_sin(angle + 1.5707963267948966);
}

void rmsnorm(double* out, const double* x, const double* w, int w_off, int n) {
    double ss = 0.0;
    for (int i = 0; i < n; ++i) {
        double v = x[i];
        ss += v * v;
    }
    double inv = 1.0 / std::sqrt(ss / static_cast<double>(n) + 1.0e-5);
    for (int i = 0; i < n; ++i) {
        out[i] = x[i] * inv * w[w_off + i];
    }
}

void q8_gemv(double* out, const double* x, const int64_t* qw, const double* qs,
             int w_off, int s_off, int rows, int cols) {
    constexpr int gs = 16;
    int g_per_row = cols / gs;
    for (int r = 0; r < rows; ++r) {
        double acc = 0.0;
        int row_w = w_off + r * cols;
        int row_s = s_off + r * g_per_row;
        for (int g = 0; g < g_per_row; ++g) {
            int base = row_w + g * gs;
            double dot = 0.0;
            for (int k = 0; k < gs; ++k) {
                dot += static_cast<double>(qw[base + k]) * x[g * gs + k];
            }
            acc += dot * qs[row_s + g];
        }
        out[r] = acc;
    }
}

}  // namespace

int main() {
    constexpr int dim = 64;
    constexpr int hidden = 128;
    constexpr int n_heads = 4;
    constexpr int head_dim = 16;
    constexpr int seq_len = 32;
    constexpr int layers = 2;
    constexpr int vocab = 64;
    constexpr int gs = 16;

    uint64_t rng = 20261205ULL;

    std::vector<double> tok_emb(static_cast<size_t>(vocab * dim));
    for (int i = 0; i < vocab * dim; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        tok_emb[static_cast<size_t>(i)] =
            static_cast<double>(static_cast<int64_t>(rng % 201ULL) - 100) / 1000.0;
    }

    std::vector<double> rms_w(static_cast<size_t>((layers * 2 + 1) * dim));
    for (int i = 0; i < (layers * 2 + 1) * dim; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        rms_w[static_cast<size_t>(i)] = 0.8 + static_cast<double>(rng % 41ULL) / 100.0;
    }

    constexpr int layer_w_elems = 4 * dim * dim + 3 * hidden * dim;
    constexpr int total_w = layers * layer_w_elems + vocab * dim;
    constexpr int total_s = total_w / gs;

    std::vector<int64_t> qw(static_cast<size_t>(total_w));
    for (int i = 0; i < total_w; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        qw[static_cast<size_t>(i)] = static_cast<int64_t>(rng & 127ULL) - 64;
    }

    std::vector<double> qs(static_cast<size_t>(total_s));
    for (int i = 0; i < total_s; ++i) {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        qs[static_cast<size_t>(i)] = (0.5 + static_cast<double>(rng % 51ULL) / 100.0) / 512.0;
    }

    constexpr int half_hd = head_dim / 2;
    std::array<double, 32 * 8> rope_cos{};
    std::array<double, 32 * 8> rope_sin{};
    for (int pos = 0; pos < seq_len; ++pos) {
        for (int j = 0; j < half_hd; ++j) {
            double theta = static_cast<double>(pos) / static_cast<double>(1ULL << j);
            rope_cos[static_cast<size_t>(pos * half_hd + j)] = poly_cos(theta);
            rope_sin[static_cast<size_t>(pos * half_hd + j)] = poly_sin(theta);
        }
    }

    std::array<double, 64> x{};
    std::array<double, 64> xb{};
    std::array<double, 64> xb2{};
    std::array<double, 64> q{};
    std::array<double, 64> k{};
    std::array<double, 64> v{};
    std::array<double, 32> att{};
    std::array<double, 128> hb{};
    std::array<double, 128> hb2{};
    std::array<double, 64> logits{};
    std::vector<double> k_cache(static_cast<size_t>(layers * seq_len * dim), 0.0);
    std::vector<double> v_cache(static_cast<size_t>(layers * seq_len * dim), 0.0);

    int64_t argmax_sum = 0;
    double logit_sum = 0.0;
    int token = 7;
    double inv_sqrt_hd = 1.0 / std::sqrt(static_cast<double>(head_dim));

    for (int seq_rep = 0; seq_rep < 16; ++seq_rep) {
        token = (token + seq_rep * 5 + 3) % vocab;
        for (int pos = 0; pos < seq_len; ++pos) {
            for (int i = 0; i < dim; ++i) {
                x[static_cast<size_t>(i)] = tok_emb[static_cast<size_t>(token * dim + i)];
            }
            for (int l = 0; l < layers; ++l) {
                int lw_base = l * layer_w_elems;
                int rm_att_off = l * 2 * dim;
                int rm_ffn_off = rm_att_off + dim;
                rmsnorm(xb.data(), x.data(), rms_w.data(), rm_att_off, dim);

                int wq_off = lw_base;
                int wk_off = wq_off + dim * dim;
                int wv_off = wk_off + dim * dim;
                int wo_off = wv_off + dim * dim;
                int w1_off = wo_off + dim * dim;
                int w2_off = w1_off + hidden * dim;
                int w3_off = w2_off + dim * hidden;

                q8_gemv(q.data(), xb.data(), qw.data(), qs.data(), wq_off, wq_off / gs, dim, dim);
                q8_gemv(k.data(), xb.data(), qw.data(), qs.data(), wk_off, wk_off / gs, dim, dim);
                q8_gemv(v.data(), xb.data(), qw.data(), qs.data(), wv_off, wv_off / gs, dim, dim);

                for (int h = 0; h < n_heads; ++h) {
                    int base_h = h * head_dim;
                    for (int j = 0; j < half_hd; ++j) {
                        double cr = rope_cos[static_cast<size_t>(pos * half_hd + j)];
                        double sr = rope_sin[static_cast<size_t>(pos * half_hd + j)];
                        int i0 = base_h + 2 * j;
                        int i1 = i0 + 1;
                        double q0 = q[static_cast<size_t>(i0)];
                        double q1 = q[static_cast<size_t>(i1)];
                        q[static_cast<size_t>(i0)] = q0 * cr - q1 * sr;
                        q[static_cast<size_t>(i1)] = q0 * sr + q1 * cr;
                        double k0 = k[static_cast<size_t>(i0)];
                        double k1 = k[static_cast<size_t>(i1)];
                        k[static_cast<size_t>(i0)] = k0 * cr - k1 * sr;
                        k[static_cast<size_t>(i1)] = k0 * sr + k1 * cr;
                    }
                }

                int kv_off = (l * seq_len + pos) * dim;
                for (int i = 0; i < dim; ++i) {
                    k_cache[static_cast<size_t>(kv_off + i)] = k[static_cast<size_t>(i)];
                    v_cache[static_cast<size_t>(kv_off + i)] = v[static_cast<size_t>(i)];
                }

                for (int h = 0; h < n_heads; ++h) {
                    int base_h = h * head_dim;
                    double max_a = -1.0e9;
                    for (int t = 0; t <= pos; ++t) {
                        int tk_off = (l * seq_len + t) * dim + base_h;
                        double dot = 0.0;
                        for (int d = 0; d < head_dim; ++d) {
                            dot += q[static_cast<size_t>(base_h + d)] *
                                   k_cache[static_cast<size_t>(tk_off + d)];
                        }
                        double sc = dot * inv_sqrt_hd;
                        att[static_cast<size_t>(t)] = sc;
                        if (sc > max_a) max_a = sc;
                    }
                    double esum = 0.0;
                    for (int t = 0; t <= pos; ++t) {
                        double ev = poly_exp(att[static_cast<size_t>(t)] - max_a);
                        att[static_cast<size_t>(t)] = ev;
                        esum += ev;
                    }
                    double inv_esum = 1.0 / esum;
                    for (int d = 0; d < head_dim; ++d) {
                        double wsum = 0.0;
                        for (int t = 0; t <= pos; ++t) {
                            int tv_off = (l * seq_len + t) * dim + base_h;
                            wsum += (att[static_cast<size_t>(t)] * inv_esum) *
                                    v_cache[static_cast<size_t>(tv_off + d)];
                        }
                        xb[static_cast<size_t>(base_h + d)] = wsum;
                    }
                }

                q8_gemv(xb2.data(), xb.data(), qw.data(), qs.data(), wo_off, wo_off / gs, dim, dim);
                for (int i = 0; i < dim; ++i) x[static_cast<size_t>(i)] += xb2[static_cast<size_t>(i)];

                rmsnorm(xb.data(), x.data(), rms_w.data(), rm_ffn_off, dim);
                q8_gemv(hb.data(), xb.data(), qw.data(), qs.data(), w1_off, w1_off / gs, hidden, dim);
                q8_gemv(hb2.data(), xb.data(), qw.data(), qs.data(), w3_off, w3_off / gs, hidden, dim);
                for (int i = 0; i < hidden; ++i) {
                    double v1 = hb[static_cast<size_t>(i)];
                    double sig = 0.5 + 0.5 * v1 / (1.0 + std::fabs(v1));
                    hb[static_cast<size_t>(i)] = (v1 * sig) * hb2[static_cast<size_t>(i)];
                }
                q8_gemv(xb2.data(), hb.data(), qw.data(), qs.data(), w2_off, w2_off / gs, dim, hidden);
                for (int i = 0; i < dim; ++i) x[static_cast<size_t>(i)] += xb2[static_cast<size_t>(i)];
            }

            rmsnorm(xb.data(), x.data(), rms_w.data(), layers * 2 * dim, dim);
            int cls_off = layers * layer_w_elems;
            q8_gemv(logits.data(), xb.data(), qw.data(), qs.data(), cls_off, cls_off / gs, vocab, dim);
            int best_id = 0;
            double best_val = logits[0];
            for (int i = 1; i < vocab; ++i) {
                if (logits[static_cast<size_t>(i)] > best_val) {
                    best_val = logits[static_cast<size_t>(i)];
                    best_id = i;
                }
            }
            argmax_sum += best_id;
            logit_sum += std::fabs(best_val);
            token = (best_id + pos + 1) % vocab;
        }
    }

    std::printf("%lld\n%lld\n",
                static_cast<long long>(argmax_sum),
                static_cast<long long>(static_cast<int64_t>(std::floor(logit_sum * 1000.0 + 0.5))));
    return 0;
}
