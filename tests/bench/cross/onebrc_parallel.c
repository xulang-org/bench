/* Portable C11 pthreads / Win32 8-worker onebrc_parallel benchmark peer */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MOD_V 1000000007LL
#define N_WORKERS 8
#define N_CHUNKS 64
#define N_ST 128
#define ROWS 49152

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

static BoundedChan g_job_ch[N_WORKERS];
static BoundedChan g_res_ch;

#ifdef _WIN32
static unsigned __stdcall worker_fn(void *arg) {
#else
static void *worker_fn(void *arg) {
#endif
    BoundedChan *rx = (BoundedChan *)arg;
    int64_t st_min[N_ST];
    int64_t st_max[N_ST];
    int64_t st_sum[N_ST];
    int64_t st_cnt[N_ST];
    uint8_t line[16];

    for (;;) {
        int64_t tid = chan_recv(rx);
        if (tid < 0) {
            break;
        }
        for (int s = 0; s < N_ST; s++) {
            st_min[s] = 99999;
            st_max[s] = -99999;
            st_sum[s] = 0;
            st_cnt[s] = 0;
        }

        int64_t rng = (tid + 1) * 1000003LL + 77777LL;
        for (int r = 0; r < ROWS; r++) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int sid = (int)((rng >> 8) & 127);
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            int64_t t_val = (rng % 999) - 499;

            line[0] = (uint8_t)'S';
            line[1] = (uint8_t)('0' + (sid / 100));
            line[2] = (uint8_t)('0' + ((sid / 10) % 10));
            line[3] = (uint8_t)('0' + (sid % 10));
            line[4] = (uint8_t)';';
            int slen = 5;
            int64_t tv = t_val;
            if (t_val < 0) {
                line[slen++] = (uint8_t)'-';
                tv = -t_val;
            }
            int64_t whole = tv / 10;
            int64_t frac = tv % 10;
            if (whole >= 10) {
                line[slen++] = (uint8_t)('0' + (whole / 10));
            }
            line[slen] = (uint8_t)('0' + (whole % 10));
            line[slen + 1] = (uint8_t)'.';
            line[slen + 2] = (uint8_t)('0' + frac);
            line[slen + 3] = (uint8_t)'\n';

            int pos = 1;
            int psid = 0;
            while (line[pos] != (uint8_t)';') {
                psid = psid * 10 + (int)(line[pos] - (uint8_t)'0');
                pos++;
            }
            pos++;
            int neg = 0;
            if (line[pos] == (uint8_t)'-') {
                neg = 1;
                pos++;
            }
            int64_t ptemp = 0;
            while (line[pos] != (uint8_t)'\n') {
                uint8_t b = line[pos];
                if (b != (uint8_t)'.') {
                    ptemp = ptemp * 10 + (int64_t)(b - (uint8_t)'0');
                }
                pos++;
            }
            if (neg) {
                ptemp = -ptemp;
            }
            if (ptemp < st_min[psid]) st_min[psid] = ptemp;
            if (ptemp > st_max[psid]) st_max[psid] = ptemp;
            st_sum[psid] += ptemp;
            st_cnt[psid] += 1;
        }

        int64_t lh = tid + 1;
        for (int s = 0; s < N_ST; s++) {
            if (st_cnt[s] > 0) {
                int64_t mn_m = ((st_min[s] % MOD_V) + MOD_V) % MOD_V;
                int64_t sm_m = ((st_sum[s] % MOD_V) + MOD_V) % MOD_V;
                int64_t mx_m = ((st_max[s] % MOD_V) + MOD_V) % MOD_V;
                lh = (lh * 131LL + mn_m + sm_m * 3LL + mx_m * 7LL + st_cnt[s] * 13LL) % MOD_V;
            }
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

    for (int tid = 0; tid < N_CHUNKS; tid++) {
        chan_send(&g_job_ch[tid & 7], (int64_t)tid);
    }
    for (int w = 0; w < N_WORKERS; w++) {
        chan_send(&g_job_ch[w], -1);
    }

    int64_t slot_hash[N_CHUNKS];
    memset(slot_hash, 0, sizeof(slot_hash));
    for (int i = 0; i < N_CHUNKS; i++) {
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
    for (int tid = 0; tid < N_CHUNKS; tid++) {
        ck = (ck * 31LL + slot_hash[tid]) % MOD_V;
    }
    printf("%lld\n%lld\n", (long long)(N_CHUNKS * ROWS), (long long)ck);
    return 0;
}
