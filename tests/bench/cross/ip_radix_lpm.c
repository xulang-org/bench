#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    const int64_t mod_v = 1000000007;
    const int n_prefixes = 16384;
    const int n_lookups = 400000;
    const int max_nodes = 262144;

    int32_t *ch0 = (int32_t *)malloc((size_t)max_nodes * sizeof(int32_t));
    int32_t *ch1 = (int32_t *)malloc((size_t)max_nodes * sizeof(int32_t));
    int32_t *nhop = (int32_t *)malloc((size_t)max_nodes * sizeof(int32_t));
    for (int i = 0; i < max_nodes; i++) { ch0[i] = -1; ch1[i] = -1; nhop[i] = -1; }
    int32_t n_nodes = 1;
    int64_t rng = 77553311;

    for (int pi = 0; pi < n_prefixes; pi++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t lo = rng & 65535;
        int64_t ip = (hi << 16) | lo;
        int plen = 8 + (int)((rng >> 16) % 25);
        int32_t hop = 1 + (pi & 1023);
        int32_t cur = 0;
        int limit = 32 - plen;
        for (int b = 31; b >= limit; b--) {
            if (((ip >> b) & 1) == 0) {
                if (ch0[cur] == -1) ch0[cur] = n_nodes++;
                cur = ch0[cur];
            } else {
                if (ch1[cur] == -1) ch1[cur] = n_nodes++;
                cur = ch1[cur];
            }
        }
        nhop[cur] = hop;
    }

    int64_t matched = 0, ck = 0;
    for (int li = 0; li < n_lookups; li++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t hi = rng & 65535;
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t lo = rng & 65535;
        int64_t ip = (hi << 16) | lo;
        if ((li % 100) == 0) {
            int plen = 12 + (int)((rng >> 16) % 17);
            int32_t hop = 1025 + ((li / 100) & 511);
            int32_t cur = 0;
            int limit = 32 - plen;
            for (int b = 31; b >= limit; b--) {
                if (((ip >> b) & 1) == 0) {
                    if (ch0[cur] == -1) ch0[cur] = n_nodes++;
                    cur = ch0[cur];
                } else {
                    if (ch1[cur] == -1) ch1[cur] = n_nodes++;
                    cur = ch1[cur];
                }
            }
            nhop[cur] = hop;
        }
        int32_t cur = 0, best_hop = -1;
        for (int b = 31; b >= 0 && cur != -1; b--) {
            if (nhop[cur] != -1) best_hop = nhop[cur];
            cur = (((ip >> b) & 1) == 0) ? ch0[cur] : ch1[cur];
        }
        if (cur != -1 && nhop[cur] != -1) best_hop = nhop[cur];
        if (best_hop != -1) {
            matched++;
            ck = (ck * 31 + best_hop) % mod_v;
        }
    }
    printf("%" PRId64 "\n%" PRId64 "\n", matched, ck);
    free(ch0); free(ch1); free(nhop);
    return 0;
}
