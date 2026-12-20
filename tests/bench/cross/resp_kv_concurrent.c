/* Portable C11 pthreads / Win32 8-worker resp_kv_concurrent benchmark peer */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MOD_V 1000000007LL
#define N_WORKERS 8
#define N_BATCHES 64
#define N_CMDS 20480
#define HT_CAP 1024

#ifdef _WIN32
#include <windows.h>
#include <process.h>
#else
#include <pthread.h>
#endif

typedef struct {
#ifdef _WIN32
    CRITICAL_SECTION mu;
    CONDITION_VARIABLE not_empty;
    CONDITION_VARIABLE not_full;
#else
    pthread_mutex_t mu;
    pthread_cond_t not_empty;
    pthread_cond_t not_full;
#endif
    int64_t buf[64];
    int cap;
    int head;
    int count;
} BoundedChan;

static void chan_init(BoundedChan *c, int cap) {
    c->cap = cap;
    c->head = 0;
    c->count = 0;
#ifdef _WIN32
    InitializeCriticalSection(&c->mu);
    InitializeConditionVariable(&c->not_empty);
    InitializeConditionVariable(&c->not_full);
#else
    pthread_mutex_init(&c->mu, NULL);
    pthread_cond_init(&c->not_empty, NULL);
    pthread_cond_init(&c->not_full, NULL);
#endif
}

static void chan_send(BoundedChan *c, int64_t v) {
#ifdef _WIN32
    EnterCriticalSection(&c->mu);
    while (c->count >= c->cap) {
        SleepConditionVariableCS(&c->not_full, &c->mu, INFINITE);
    }
    c->buf[(c->head + c->count) % c->cap] = v;
    c->count++;
    WakeConditionVariable(&c->not_empty);
    LeaveCriticalSection(&c->mu);
#else
    pthread_mutex_lock(&c->mu);
    while (c->count >= c->cap) {
        pthread_cond_wait(&c->not_full, &c->mu);
    }
    c->buf[(c->head + c->count) % c->cap] = v;
    c->count++;
    pthread_cond_signal(&c->not_empty);
    pthread_mutex_unlock(&c->mu);
#endif
}

static int64_t chan_recv(BoundedChan *c) {
    int64_t v;
#ifdef _WIN32
    EnterCriticalSection(&c->mu);
    while (c->count == 0) {
        SleepConditionVariableCS(&c->not_empty, &c->mu, INFINITE);
    }
    v = c->buf[c->head];
    c->head = (c->head + 1) % c->cap;
    c->count--;
    WakeConditionVariable(&c->not_full);
    LeaveCriticalSection(&c->mu);
#else
    pthread_mutex_lock(&c->mu);
    while (c->count == 0) {
        pthread_cond_wait(&c->not_empty, &c->mu);
    }
    v = c->buf[c->head];
    c->head = (c->head + 1) % c->cap;
    c->count--;
    pthread_cond_signal(&c->not_full);
    pthread_mutex_unlock(&c->mu);
#endif
    return v;
}

static int append_int_bytes(uint8_t *buf, int pos, int64_t val) {
    int p = pos;
    int64_t v = val;
    if (v == 0) {
        buf[p] = (uint8_t)'0';
        return p + 1;
    }
    if (v < 0) {
        buf[p++] = (uint8_t)'-';
        v = -v;
    }
    int64_t div = 1;
    while (v / div >= 10) {
        div *= 10;
    }
    while (div > 0) {
        buf[p++] = (uint8_t)('0' + (v / div));
        v %= div;
        div /= 10;
    }
    return p;
}

static BoundedChan g_job_ch[N_WORKERS];
static BoundedChan g_res_ch;

#ifdef _WIN32
static unsigned __stdcall worker_fn(void *arg) {
#else
static void *worker_fn(void *arg) {
#endif
    BoundedChan *rx = (BoundedChan *)arg;
    uint8_t ht_state[HT_CAP];
    int64_t ht_key[HT_CAP];
    int64_t ht_val[HT_CAP];
    uint8_t cmd_buf[64];
    uint8_t resp_buf[64];

    for (;;) {
        int64_t tid = chan_recv(rx);
        if (tid < 0) {
            break;
        }
        memset(ht_state, 0, sizeof(ht_state));
        memset(ht_key, 0, sizeof(ht_key));
        memset(ht_val, 0, sizeof(ht_val));

        int64_t rng = (tid + 1) * 1000003LL + 314159LL;
        int64_t lh = tid + 1;
        for (int c = 0; c < N_CMDS; c++) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int op = (int)((rng >> 8) & 3);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int kid = (int)((rng >> 8) & 511);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t val = (rng >> 8) % 100000LL;

            int cp = 0;
            cmd_buf[cp] = (uint8_t)'*';
            cmd_buf[cp + 1] = (uint8_t)(op == 0 ? '3' : '2');
            cmd_buf[cp + 2] = (uint8_t)'\r';
            cmd_buf[cp + 3] = (uint8_t)'\n';
            cp += 4;
            if (op == 0) {
                memcpy(cmd_buf + cp, "$3\r\nSET\r\n", 9);
                cp += 9;
            } else if (op == 1) {
                memcpy(cmd_buf + cp, "$3\r\nGET\r\n", 9);
                cp += 9;
            } else if (op == 2) {
                memcpy(cmd_buf + cp, "$4\r\nINCR\r\n", 10);
                cp += 10;
            } else {
                memcpy(cmd_buf + cp, "$3\r\nDEL\r\n", 9);
                cp += 9;
            }
            memcpy(cmd_buf + cp, "$4\r\nK", 5);
            cmd_buf[cp + 5] = (uint8_t)('0' + (kid / 100));
            cmd_buf[cp + 6] = (uint8_t)('0' + ((kid / 10) % 10));
            cmd_buf[cp + 7] = (uint8_t)('0' + (kid % 10));
            cmd_buf[cp + 8] = (uint8_t)'\r';
            cmd_buf[cp + 9] = (uint8_t)'\n';
            cp += 10;
            if (op == 0) {
                memcpy(cmd_buf + cp, "$5\r\n", 4);
                cmd_buf[cp + 4] = (uint8_t)('0' + (val / 10000));
                cmd_buf[cp + 5] = (uint8_t)('0' + ((val / 1000) % 10));
                cmd_buf[cp + 6] = (uint8_t)('0' + ((val / 100) % 10));
                cmd_buf[cp + 7] = (uint8_t)('0' + ((val / 10) % 10));
                cmd_buf[cp + 8] = (uint8_t)('0' + (val % 10));
                cmd_buf[cp + 9] = (uint8_t)'\r';
                cmd_buf[cp + 10] = (uint8_t)'\n';
            }

            int p = 1;
            int argc = (int)(cmd_buf[p] - (uint8_t)'0');
            p += 4;
            int cmd_len = (int)(cmd_buf[p] - (uint8_t)'0');
            p += 3;
            uint8_t cmd_c0 = cmd_buf[p];
            p += cmd_len + 3;
            int key_len = (int)(cmd_buf[p] - (uint8_t)'0');
            p += 3;
            int64_t kh = 2166136261LL;
            int k_end = p + key_len;
            while (p < k_end) {
                kh = ((kh ^ (int64_t)cmd_buf[p]) * 16777619LL) & 2147483647LL;
                p++;
            }
            p += 2;
            int64_t pval = 0;
            if (argc == 3) {
                p += 1;
                int vlen = 0;
                while (cmd_buf[p] != (uint8_t)'\r') {
                    vlen = vlen * 10 + (int)(cmd_buf[p] - (uint8_t)'0');
                    p++;
                }
                p += 2;
                int vend = p + vlen;
                while (p < vend) {
                    pval = pval * 10 + (int64_t)(cmd_buf[p] - (uint8_t)'0');
                    p++;
                }
            }

            int slot = (int)(kh & 1023);
            int first_tomb = -1;
            int found = -1;
            for (int pr = 0; pr < HT_CAP; pr++) {
                uint8_t st = ht_state[slot];
                if (st == 0) {
                    break;
                } else if (st == 2) {
                    if (first_tomb == -1) first_tomb = slot;
                } else if (ht_key[slot] == kh) {
                    found = slot;
                    break;
                }
                slot = (slot + 1) & 1023;
            }

            int rp = 0;
            if (cmd_c0 == (uint8_t)'S') {
                int dst = found != -1 ? found : (first_tomb != -1 ? first_tomb : slot);
                if (found == -1) {
                    ht_state[dst] = 1;
                    ht_key[dst] = kh;
                }
                ht_val[dst] = pval;
                memcpy(resp_buf, "+OK\r\n", 5);
                rp = 5;
            } else if (cmd_c0 == (uint8_t)'G') {
                if (found == -1) {
                    memcpy(resp_buf, "$-1\r\n", 5);
                    rp = 5;
                } else {
                    int64_t gv = ht_val[found];
                    resp_buf[0] = (uint8_t)'$';
                    int64_t nd = 1;
                    int64_t tmp_v = gv < 0 ? -gv : gv;
                    while (tmp_v >= 10) {
                        nd++;
                        tmp_v /= 10;
                    }
                    int lp = append_int_bytes(resp_buf, 1, nd);
                    resp_buf[lp] = (uint8_t)'\r';
                    resp_buf[lp + 1] = (uint8_t)'\n';
                    rp = append_int_bytes(resp_buf, lp + 2, gv);
                    resp_buf[rp] = (uint8_t)'\r';
                    resp_buf[rp + 1] = (uint8_t)'\n';
                    rp += 2;
                }
            } else if (cmd_c0 == (uint8_t)'I') {
                int dst = found;
                if (dst == -1) {
                    dst = first_tomb != -1 ? first_tomb : slot;
                    ht_state[dst] = 1;
                    ht_key[dst] = kh;
                    ht_val[dst] = 0;
                }
                ht_val[dst] += 1;
                resp_buf[0] = (uint8_t)':';
                rp = append_int_bytes(resp_buf, 1, ht_val[dst]);
                resp_buf[rp] = (uint8_t)'\r';
                resp_buf[rp + 1] = (uint8_t)'\n';
                rp += 2;
            } else {
                uint8_t deleted = 0;
                if (found != -1) {
                    ht_state[found] = 2;
                    deleted = 1;
                }
                resp_buf[0] = (uint8_t)':';
                resp_buf[1] = (uint8_t)('0' + deleted);
                resp_buf[2] = (uint8_t)'\r';
                resp_buf[3] = (uint8_t)'\n';
                rp = 4;
            }

            int64_t rh = (int64_t)rp;
            for (int bi = 0; bi < rp; bi++) {
                rh = (rh * 37LL + (int64_t)resp_buf[bi]) % MOD_V;
            }
            lh = (lh * 131LL + rh) % MOD_V;
        }
        chan_send(&g_res_ch, lh * 128LL + tid);
    }
    return 0;
}

int main(void) {
    for (int w = 0; w < N_WORKERS; w++) {
        chan_init(&g_job_ch[w], 16);
    }
    chan_init(&g_res_ch, 64);

#ifdef _WIN32
    HANDLE th[N_WORKERS];
    for (int w = 0; w < N_WORKERS; w++) {
        th[w] = (HANDLE)_beginthreadex(NULL, 0, worker_fn, &g_job_ch[w], 0, NULL);
    }
#else
    pthread_t th[N_WORKERS];
    for (int w = 0; w < N_WORKERS; w++) {
        pthread_create(&th[w], NULL, worker_fn, &g_job_ch[w]);
    }
#endif

    for (int tid = 0; tid < N_BATCHES; tid++) {
        chan_send(&g_job_ch[tid & 7], (int64_t)tid);
    }
    for (int w = 0; w < N_WORKERS; w++) {
        chan_send(&g_job_ch[w], -1);
    }

    int64_t slot_hash[N_BATCHES];
    memset(slot_hash, 0, sizeof(slot_hash));
    for (int i = 0; i < N_BATCHES; i++) {
        int64_t packed = chan_recv(&g_res_ch);
        slot_hash[packed & 127] = packed >> 7;
    }

#ifdef _WIN32
    for (int w = 0; w < N_WORKERS; w++) {
        WaitForSingleObject(th[w], INFINITE);
        CloseHandle(th[w]);
    }
#else
    for (int w = 0; w < N_WORKERS; w++) {
        pthread_join(th[w], NULL);
    }
#endif

    int64_t ck = 0;
    for (int tid = 0; tid < N_BATCHES; tid++) {
        ck = (ck * 31LL + slot_hash[tid]) % MOD_V;
    }
    printf("%lld\n%lld\n", (long long)(N_BATCHES * N_CMDS), (long long)ck);
    return 0;
}
