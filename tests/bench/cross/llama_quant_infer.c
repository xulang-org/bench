#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static double poly_exp(double x) {
    double cx = x;
    if (cx < -20.0) cx = -20.0;
    if (cx > 0.0) cx = 0.0;
    const double ln2 = 0.6931471805599453;
    const double inv_ln2 = 1.4426950408889634;
    int64_t k = (int64_t)floor(cx * inv_ln2 + 0.5);
    double r = cx - (double)k * ln2;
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
        k++;
    }
    return p;
}

static double poly_sin(double angle) {
    const double two_pi = 6.283185307179586;
    const double pi = 3.141592653589793;
    const double half_pi = 1.5707963267948966;
    double x = angle - two_pi * floor(angle / two_pi);
    if (x > pi) x -= two_pi;
    if (x > half_pi) x = pi - x;
    else if (x < -half_pi) x = -pi - x;
    double x2 = x * x;
    return x * (1.0 - x2 * (1.0 / 6.0 - x2 * (1.0 / 120.0 - x2 * (1.0 / 5040.0 - x2 * (1.0 / 362880.0 - x2 / 39916800.0)))));
}

static double poly_cos(double angle) {
    return poly_sin(angle + 1.5707963267948966);
}

static void rmsnorm(double *out, const double *x, const double *w, int w_off, int n) {
    double ss = 0.0;
    for (int i = 0; i < n; i++) {
        double v = x[i];
        ss += v * v;
    }
    double inv = 1.0 / sqrt(ss / (double)n + 1.0e-5);
    for (int i = 0; i < n; i++) {
        out[i] = x[i] * inv * w[w_off + i];
    }
}

static void q8_gemv(double *out, const double *x, const int64_t *qw, const double *qs,
                    int w_off, int s_off, int rows, int cols) {
    const int gs = 16;
    int g_per_row = cols / gs;
    for (int r = 0; r < rows; r++) {
        double acc = 0.0;
        int row_w = w_off + r * cols;
        int row_s = s_off + r * g_per_row;
        for (int g = 0; g < g_per_row; g++) {
            int base = row_w + g * gs;
            double dot = 0.0;
            for (int k = 0; k < gs; k++) {
                dot += (double)qw[base + k] * x[g * gs + k];
            }
            acc += dot * qs[row_s + g];
        }
        out[r] = acc;
    }
}

int main(void) {
    const int dim = 64, hidden = 128, n_heads = 4, head_dim = 16, seq_len = 32, layers = 2, vocab = 64, gs = 16;
    int64_t rng = 20261205LL;

    double *tok_emb = (double *)malloc((size_t)(vocab * dim) * sizeof(double));
    for (int i = 0; i < vocab * dim; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        tok_emb[i] = (double)((rng % 201) - 100) / 1000.0;
    }
    double *rms_w = (double *)malloc((size_t)((layers * 2 + 1) * dim) * sizeof(double));
    for (int i = 0; i < (layers * 2 + 1) * dim; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        rms_w[i] = 0.8 + (double)(rng % 41) / 100.0;
    }
    int layer_w_elems = 4 * dim * dim + 3 * hidden * dim;
    int total_w = layers * layer_w_elems + vocab * dim;
    int total_s = total_w / gs;
    int64_t *qw = (int64_t *)malloc((size_t)total_w * sizeof(int64_t));
    for (int i = 0; i < total_w; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        qw[i] = (rng & 127) - 64;
    }
    double *qs = (double *)malloc((size_t)total_s * sizeof(double));
    for (int i = 0; i < total_s; i++) {
        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
        qs[i] = (0.5 + (double)(rng % 51) / 100.0) / 512.0;
    }

    int half_hd = head_dim / 2;
    double rope_cos[32 * 8], rope_sin[32 * 8];
    for (int pos = 0; pos < seq_len; pos++) {
        for (int j = 0; j < half_hd; j++) {
            double theta = (double)pos / (double)(1LL << j);
            rope_cos[pos * half_hd + j] = poly_cos(theta);
            rope_sin[pos * half_hd + j] = poly_sin(theta);
        }
    }

    double x[64], xb[64], xb2[64], q[64], k[64], v[64], att[32], hb[128], hb2[128], logits[64];
    double *k_cache = (double *)calloc((size_t)(layers * seq_len * dim), sizeof(double));
    double *v_cache = (double *)calloc((size_t)(layers * seq_len * dim), sizeof(double));

    int64_t argmax_sum = 0;
    double logit_sum = 0.0;
    int token = 7;
    double inv_sqrt_hd = 1.0 / sqrt((double)head_dim);

    for (int seq_rep = 0; seq_rep < 16; seq_rep++) {
        token = (token + seq_rep * 5 + 3) % vocab;
        for (int pos = 0; pos < seq_len; pos++) {
            for (int i = 0; i < dim; i++) x[i] = tok_emb[token * dim + i];
            for (int l = 0; l < layers; l++) {
                int lw_base = l * layer_w_elems;
                int rm_att_off = l * 2 * dim;
                int rm_ffn_off = rm_att_off + dim;
                rmsnorm(xb, x, rms_w, rm_att_off, dim);

                int wq_off = lw_base;
                int wk_off = wq_off + dim * dim;
                int wv_off = wk_off + dim * dim;
                int wo_off = wv_off + dim * dim;
                int w1_off = wo_off + dim * dim;
                int w2_off = w1_off + hidden * dim;
                int w3_off = w2_off + dim * hidden;

                q8_gemv(q, xb, qw, qs, wq_off, wq_off / gs, dim, dim);
                q8_gemv(k, xb, qw, qs, wk_off, wk_off / gs, dim, dim);
                q8_gemv(v, xb, qw, qs, wv_off, wv_off / gs, dim, dim);

                for (int h = 0; h < n_heads; h++) {
                    int base_h = h * head_dim;
                    for (int j = 0; j < half_hd; j++) {
                        double cr = rope_cos[pos * half_hd + j];
                        double sr = rope_sin[pos * half_hd + j];
                        int i0 = base_h + 2 * j, i1 = i0 + 1;
                        double q0 = q[i0], q1 = q[i1];
                        q[i0] = q0 * cr - q1 * sr;
                        q[i1] = q0 * sr + q1 * cr;
                        double k0 = k[i0], k1 = k[i1];
                        k[i0] = k0 * cr - k1 * sr;
                        k[i1] = k0 * sr + k1 * cr;
                    }
                }

                int kv_off = (l * seq_len + pos) * dim;
                for (int i = 0; i < dim; i++) {
                    k_cache[kv_off + i] = k[i];
                    v_cache[kv_off + i] = v[i];
                }

                for (int h = 0; h < n_heads; h++) {
                    int base_h = h * head_dim;
                    double max_a = -1.0e9;
                    for (int t = 0; t <= pos; t++) {
                        int tk_off = (l * seq_len + t) * dim + base_h;
                        double dot = 0.0;
                        for (int d = 0; d < head_dim; d++) dot += q[base_h + d] * k_cache[tk_off + d];
                        double sc = dot * inv_sqrt_hd;
                        att[t] = sc;
                        if (sc > max_a) max_a = sc;
                    }
                    double esum = 0.0;
                    for (int t = 0; t <= pos; t++) {
                        double ev = poly_exp(att[t] - max_a);
                        att[t] = ev;
                        esum += ev;
                    }
                    double inv_esum = 1.0 / esum;
                    for (int d = 0; d < head_dim; d++) {
                        double wsum = 0.0;
                        for (int t = 0; t <= pos; t++) {
                            int tv_off = (l * seq_len + t) * dim + base_h;
                            wsum += (att[t] * inv_esum) * v_cache[tv_off + d];
                        }
                        xb[base_h + d] = wsum;
                    }
                }

                q8_gemv(xb2, xb, qw, qs, wo_off, wo_off / gs, dim, dim);
                for (int i = 0; i < dim; i++) x[i] += xb2[i];

                rmsnorm(xb, x, rms_w, rm_ffn_off, dim);
                q8_gemv(hb, xb, qw, qs, w1_off, w1_off / gs, hidden, dim);
                q8_gemv(hb2, xb, qw, qs, w3_off, w3_off / gs, hidden, dim);
                for (int i = 0; i < hidden; i++) {
                    double v1 = hb[i];
                    double sig = 0.5 + 0.5 * v1 / (1.0 + fabs(v1));
                    hb[i] = (v1 * sig) * hb2[i];
                }
                q8_gemv(xb2, hb, qw, qs, w2_off, w2_off / gs, dim, hidden);
                for (int i = 0; i < dim; i++) x[i] += xb2[i];
            }

            rmsnorm(xb, x, rms_w, layers * 2 * dim, dim);
            int cls_off = layers * layer_w_elems;
            q8_gemv(logits, xb, qw, qs, cls_off, cls_off / gs, vocab, dim);
            int best_id = 0;
            double best_val = logits[0];
            for (int i = 1; i < vocab; i++) {
                if (logits[i] > best_val) {
                    best_val = logits[i];
                    best_id = i;
                }
            }
            argmax_sum += best_id;
            logit_sum += fabs(best_val);
            token = (best_id + pos + 1) % vocab;
        }
    }

    free(tok_emb);
    free(rms_w);
    free(qw);
    free(qs);
    free(k_cache);
    free(v_cache);
    printf("%" PRId64 "\n%" PRId64 "\n", argmax_sum, (int64_t)floor(logit_sum * 1000.0 + 0.5));
    return 0;
}
