#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int32_t N_VERTS = 512;
constexpr int32_t SRC = 0;
constexpr int32_t SINK = 511;
constexpr int32_t LAYERS = 15;
constexpr int32_t PER = 34;
constexpr int32_t MAX_EDGES = 6600;
constexpr int64_t INF_CAP = 1000000000000LL;

struct Dinic {
    std::array<int32_t, N_VERTS> head{};
    std::array<int32_t, MAX_EDGES> to{};
    std::array<int64_t, MAX_EDGES> cap{};
    std::array<int32_t, MAX_EDGES> nxt{};
    std::array<int32_t, N_VERTS> level{};
    std::array<int32_t, N_VERTS> q{};
    std::array<int32_t, N_VERTS> cur{};
    int32_t ecnt = 0;

    void reset() {
        ecnt = 0;
        head.fill(-1);
    }

    void add_edge(int32_t u, int32_t v, int64_t c) {
        int32_t e = ecnt;
        auto ue = static_cast<size_t>(e);
        auto uu = static_cast<size_t>(u);
        auto uv = static_cast<size_t>(v);
        to[ue] = v;
        cap[ue] = c;
        nxt[ue] = head[uu];
        head[uu] = e;
        int32_t e2 = e + 1;
        auto ue2 = static_cast<size_t>(e2);
        to[ue2] = u;
        cap[ue2] = 0;
        nxt[ue2] = head[uv];
        head[uv] = e2;
        ecnt = e + 2;
    }

    int64_t dfs(int32_t u, int64_t pushed) {
        if (u == SINK || pushed == 0) return pushed;
        auto uu = static_cast<size_t>(u);
        int32_t e = cur[uu];
        while (e != -1) {
            cur[uu] = e;
            auto ue = static_cast<size_t>(e);
            if (cap[ue] > 0) {
                int32_t v = to[ue];
                auto uv = static_cast<size_t>(v);
                if (level[uv] == level[uu] + 1) {
                    int64_t mn = std::min(pushed, cap[ue]);
                    int64_t tr = dfs(v, mn);
                    if (tr > 0) {
                        cap[ue] -= tr;
                        cap[ue ^ 1u] += tr;
                        return tr;
                    }
                }
            }
            e = nxt[ue];
        }
        return 0;
    }
};

}  // namespace

int main() {
    Dinic dinic;
    int64_t total_flow = 0;
    int64_t ck = 0;

    for (int32_t g = 0; g < 64; ++g) {
        int64_t rng = (1234567LL + static_cast<int64_t>(g) * 1000003LL) & 2147483647LL;
        dinic.reset();

        for (int32_t j = 0; j < PER; ++j) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            dinic.add_edge(SRC, 1 + j, 80 + ((rng >> 8) % 320));
        }

        for (int32_t L = 0; L < LAYERS; ++L) {
            int32_t base = 1 + L * PER;
            for (int32_t j = 0; j < PER; ++j) {
                int32_t u = base + j;
                if (L + 1 < LAYERS) {
                    int32_t nbase = 1 + (L + 1) * PER;
                    for (int32_t k = 0; k < 5; ++k) {
                        rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                        int32_t dst = static_cast<int32_t>((j + k * 7 + ((rng >> 16) % 5)) % PER);
                        dinic.add_edge(u, nbase + dst, 12 + ((rng >> 8) % 110));
                    }
                }
                if (L + 2 < LAYERS && (j & 1) == 0) {
                    int32_t sbase = 1 + (L + 2) * PER;
                    rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                    int32_t dst = static_cast<int32_t>((j + 11 + ((rng >> 16) % 7)) % PER);
                    dinic.add_edge(u, sbase + dst, 15 + ((rng >> 8) % 60));
                }
                rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
                dinic.add_edge(u, base + ((j + 1) % PER), 5 + ((rng >> 8) % 45));
            }
        }

        int32_t lbase = 1 + (LAYERS - 1) * PER;
        for (int32_t j = 0; j < PER; ++j) {
            rng = (rng * 1103515245LL + 12345LL) & 2147483647LL;
            dinic.add_edge(lbase + j, SINK, 80 + ((rng >> 8) % 320));
        }

        int64_t flow = 0;
        int64_t phases = 0;
        for (;;) {
            dinic.level.fill(-1);
            dinic.level[SRC] = 0;
            int32_t qh = 0;
            int32_t qt = 1;
            dinic.q[0] = SRC;
            while (qh < qt) {
                int32_t u = dinic.q[static_cast<size_t>(qh++)];
                auto uu = static_cast<size_t>(u);
                for (int32_t e = dinic.head[uu]; e != -1; e = dinic.nxt[static_cast<size_t>(e)]) {
                    auto ue = static_cast<size_t>(e);
                    if (dinic.cap[ue] > 0) {
                        int32_t v = dinic.to[ue];
                        auto uv = static_cast<size_t>(v);
                        if (dinic.level[uv] < 0) {
                            dinic.level[uv] = dinic.level[uu] + 1;
                            dinic.q[static_cast<size_t>(qt++)] = v;
                        }
                    }
                }
            }
            if (dinic.level[SINK] < 0) break;
            phases += 1;
            dinic.cur = dinic.head;
            for (;;) {
                int64_t p = dinic.dfs(SRC, INF_CAP);
                if (p == 0) break;
                flow += p;
            }
        }
        total_flow += flow;
        ck = (ck * 31 + flow * 17 + phases * 7) % MOD_V;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_flow),
                static_cast<long long>(ck));
    return 0;
}
