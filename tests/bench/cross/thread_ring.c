/* Portable C11 pthreads / Win32 503-worker thread_ring benchmark peer */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define N_WORKERS 503
#define N_HOPS 100000

#ifdef _WIN32
#include <windows.h>
#include <process.h>
typedef struct {
    CRITICAL_SECTION mu;
    CONDITION_VARIABLE cv;
    int has_msg;
    int64_t token;
    int64_t id;
    int next_idx;
} NodeSlot;
#else
#include <pthread.h>
#include <limits.h>
typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int has_msg;
    int64_t token;
    int64_t id;
    int next_idx;
} NodeSlot;
#endif

static NodeSlot g_ring[N_WORKERS];
static int64_t g_winner = 0;

static void ring_send(int idx, int64_t val) {
    NodeSlot *s = &g_ring[idx];
#ifdef _WIN32
    EnterCriticalSection(&s->mu);
    s->token = val;
    s->has_msg = 1;
    WakeConditionVariable(&s->cv);
    LeaveCriticalSection(&s->mu);
#else
    pthread_mutex_lock(&s->mu);
    s->token = val;
    s->has_msg = 1;
    pthread_cond_signal(&s->cv);
    pthread_mutex_unlock(&s->mu);
#endif
}

#ifdef _WIN32
static unsigned __stdcall ring_worker(void *arg) {
#else
static void *ring_worker(void *arg) {
#endif
    NodeSlot *me = (NodeSlot *)arg;
    for (;;) {
#ifdef _WIN32
        EnterCriticalSection(&me->mu);
        while (!me->has_msg) {
            SleepConditionVariableCS(&me->cv, &me->mu, INFINITE);
        }
        int64_t v = me->token;
        me->has_msg = 0;
        LeaveCriticalSection(&me->mu);
#else
        pthread_mutex_lock(&me->mu);
        while (!me->has_msg) {
            pthread_cond_wait(&me->cv, &me->mu);
        }
        int64_t v = me->token;
        me->has_msg = 0;
        pthread_mutex_unlock(&me->mu);
#endif
        if (v < 0) {
            if (v < -1) {
                ring_send(me->next_idx, v + 1);
            }
            break;
        }
        if (v == 0) {
            g_winner = me->id;
            ring_send(me->next_idx, -(N_WORKERS - 1));
            break;
        }
        ring_send(me->next_idx, v - 1);
    }
    return 0;
}

int main(void) {
    for (int i = 0; i < N_WORKERS; i++) {
        g_ring[i].has_msg = 0;
        g_ring[i].token = 0;
        g_ring[i].id = (int64_t)(i + 1);
        g_ring[i].next_idx = (i + 1) % N_WORKERS;
#ifdef _WIN32
        InitializeCriticalSection(&g_ring[i].mu);
        InitializeConditionVariable(&g_ring[i].cv);
#else
        pthread_mutex_init(&g_ring[i].mu, NULL);
        pthread_cond_init(&g_ring[i].cv, NULL);
#endif
    }

#ifdef _WIN32
    HANDLE th[N_WORKERS];
    for (int i = 0; i < N_WORKERS; i++) {
        th[i] = (HANDLE)_beginthreadex(NULL, 131072, ring_worker, &g_ring[i], 0, NULL);
    }
    ring_send(0, N_HOPS);
    for (int i = 0; i < N_WORKERS; i++) {
        WaitForSingleObject(th[i], INFINITE);
        CloseHandle(th[i]);
    }
#else
    pthread_t th[N_WORKERS];
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    size_t stack_sz = 131072;
#ifdef PTHREAD_STACK_MIN
    if (stack_sz < (size_t)PTHREAD_STACK_MIN) {
        stack_sz = (size_t)PTHREAD_STACK_MIN;
    }
#endif
    pthread_attr_setstacksize(&attr, stack_sz);
    for (int i = 0; i < N_WORKERS; i++) {
        pthread_create(&th[i], &attr, ring_worker, &g_ring[i]);
    }
    pthread_attr_destroy(&attr);
    ring_send(0, N_HOPS);
    for (int i = 0; i < N_WORKERS; i++) {
        pthread_join(th[i], NULL);
    }
#endif
    printf("%lld\n", (long long)g_winner);
    return 0;
}
