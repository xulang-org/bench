#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

struct NfaPool {
    std::vector<int64_t> st_kind;
    std::vector<int64_t> st_out1;
    std::vector<int64_t> st_out2;
    std::vector<int64_t> p_st;
    std::vector<int64_t> p_wh;
    std::vector<int64_t> p_next;
    std::array<int64_t, 6> start_st{};
    std::array<int64_t, 6> match_st{};
    int64_t num_pats = 0;

    NfaPool() {
        st_kind.reserve(256);
        st_out1.reserve(256);
        st_out2.reserve(256);
        p_st.reserve(256);
        p_wh.reserve(256);
        p_next.reserve(256);
    }

    static int64_t prec(int64_t op) {
        if (op == -3) return 1;
        if (op == -2) return 2;
        if (op == -4 || op == -5 || op == -6) return 3;
        return 0;
    }

    int64_t add_st(int64_t k, int64_t o1, int64_t o2) {
        int64_t idx = static_cast<int64_t>(st_kind.size());
        st_kind.push_back(k);
        st_out1.push_back(o1);
        st_out2.push_back(o2);
        return idx;
    }

    int64_t new_patch(int64_t si, int64_t wh) {
        int64_t idx = static_cast<int64_t>(p_st.size());
        p_st.push_back(si);
        p_wh.push_back(wh);
        p_next.push_back(-1);
        return idx;
    }

    int64_t append_patch(int64_t h1, int64_t t1, int64_t h2) {
        if (h1 == -1) return h2;
        if (h2 == -1) return h1;
        p_next[t1] = h2;
        return h1;
    }

    void apply_patch(int64_t head, int64_t target) {
        int64_t cur = head;
        while (cur != -1) {
            if (p_wh[cur] == 1) {
                st_out1[p_st[cur]] = target;
            } else {
                st_out2[p_st[cur]] = target;
            }
            cur = p_next[cur];
        }
    }

    void compile_pattern(std::string_view pat) {
        std::array<int64_t, 256> toks{};
        int64_t toks_len = 0;
        bool prev_atom = false;
        for (unsigned char ch : pat) {
            int64_t c = static_cast<int64_t>(ch);
            if (c == 40) {
                if (prev_atom) toks[toks_len++] = -2;
                toks[toks_len++] = -10;
                prev_atom = false;
            } else if (c == 41) {
                toks[toks_len++] = -11;
                prev_atom = true;
            } else if (c == 124) {
                toks[toks_len++] = -3;
                prev_atom = false;
            } else if (c == 42) {
                toks[toks_len++] = -4;
                prev_atom = true;
            } else if (c == 43) {
                toks[toks_len++] = -5;
                prev_atom = true;
            } else if (c == 63) {
                toks[toks_len++] = -6;
                prev_atom = true;
            } else {
                if (prev_atom) toks[toks_len++] = -2;
                toks[toks_len++] = (c == 46) ? -1 : c;
                prev_atom = true;
            }
        }

        std::array<int64_t, 256> post{};
        int64_t post_len = 0;
        std::array<int64_t, 256> ops{};
        int64_t ops_len = 0;
        for (int64_t i = 0; i < toks_len; i++) {
            int64_t t = toks[i];
            if (t >= 0 || t == -1) {
                post[post_len++] = t;
            } else if (t == -10) {
                ops[ops_len++] = t;
            } else if (t == -11) {
                while (ops_len > 0 && ops[ops_len - 1] != -10) {
                    post[post_len++] = ops[--ops_len];
                }
                if (ops_len > 0) ops_len--;
            } else {
                int64_t pt = prec(t);
                while (ops_len > 0 && ops[ops_len - 1] != -10 && prec(ops[ops_len - 1]) >= pt) {
                    post[post_len++] = ops[--ops_len];
                }
                ops[ops_len++] = t;
            }
        }
        while (ops_len > 0) {
            post[post_len++] = ops[--ops_len];
        }

        std::array<int64_t, 256> fs{}, fh{}, ft{};
        int64_t fsp = 0;
        for (int64_t i = 0; i < post_len; i++) {
            int64_t t = post[i];
            if (t >= 0 || t == -1) {
                int64_t s = add_st(t, -1, -1);
                int64_t p = new_patch(s, 1);
                fs[fsp] = s; fh[fsp] = p; ft[fsp] = p; fsp++;
            } else if (t == -2) {
                fsp--;
                int64_t s2 = fs[fsp], h2 = fh[fsp], t2 = ft[fsp];
                fsp--;
                int64_t s1 = fs[fsp], h1 = fh[fsp];
                apply_patch(h1, s2);
                fs[fsp] = s1; fh[fsp] = h2; ft[fsp] = t2; fsp++;
            } else if (t == -3) {
                fsp--;
                int64_t s2 = fs[fsp], h2 = fh[fsp], t2 = ft[fsp];
                fsp--;
                int64_t s1 = fs[fsp], h1 = fh[fsp], t1 = ft[fsp];
                int64_t s = add_st(-2, s1, s2);
                int64_t hn = append_patch(h1, t1, h2);
                fs[fsp] = s; fh[fsp] = hn; ft[fsp] = t2; fsp++;
            } else if (t == -6) {
                fsp--;
                int64_t s1 = fs[fsp], h1 = fh[fsp], t1 = ft[fsp];
                int64_t s = add_st(-2, s1, -1);
                int64_t p = new_patch(s, 2);
                int64_t hn = append_patch(h1, t1, p);
                fs[fsp] = s; fh[fsp] = hn; ft[fsp] = p; fsp++;
            } else if (t == -4) {
                fsp--;
                int64_t s1 = fs[fsp], h1 = fh[fsp];
                int64_t s = add_st(-2, s1, -1);
                apply_patch(h1, s);
                int64_t p = new_patch(s, 2);
                fs[fsp] = s; fh[fsp] = p; ft[fsp] = p; fsp++;
            } else if (t == -5) {
                fsp--;
                int64_t s1 = fs[fsp], h1 = fh[fsp];
                int64_t s = add_st(-2, s1, -1);
                apply_patch(h1, s);
                int64_t p = new_patch(s, 2);
                fs[fsp] = s1; fh[fsp] = p; ft[fsp] = p; fsp++;
            }
        }
        int64_t m = add_st(-3, -1, -1);
        apply_patch(fh[fsp - 1], m);
        start_st[num_pats] = fs[fsp - 1];
        match_st[num_pats] = m;
        num_pats += 1;
    }

    void add_state(
        int64_t* vis,
        int64_t* lst,
        int64_t& lst_len,
        int64_t* stk,
        int64_t s,
        int64_t gen
    ) const {
        int64_t sp = 0;
        stk[sp++] = s;
        while (sp > 0) {
            int64_t u = stk[--sp];
            if (u < 0 || vis[u] == gen) {
                continue;
            }
            vis[u] = gen;
            if (st_kind[u] == -2) {
                stk[sp++] = st_out2[u];
                stk[sp++] = st_out1[u];
            } else {
                lst[lst_len++] = u;
            }
        }
    }

    bool search(
        int64_t start,
        int64_t m_st,
        const int64_t* text,
        int64_t tlen,
        int64_t* vis,
        int64_t& gen_box,
        int64_t* cur,
        int64_t* nxt,
        int64_t* stk
    ) const {
        int64_t gen = gen_box + 1;
        int64_t cur_len = 0;
        add_state(vis, cur, cur_len, stk, start, gen);
        if (vis[m_st] == gen) {
            gen_box = gen;
            return true;
        }
        for (int64_t i = 0; i < tlen; i++) {
            int64_t c = text[i];
            gen += 1;
            int64_t nxt_len = 0;
            for (int64_t j = 0; j < cur_len; j++) {
                int64_t u = cur[j];
                int64_t k = st_kind[u];
                if (k == c || k == -1) {
                    add_state(vis, nxt, nxt_len, stk, st_out1[u], gen);
                }
            }
            add_state(vis, nxt, nxt_len, stk, start, gen);
            if (vis[m_st] == gen) {
                gen_box = gen;
                return true;
            }
            for (int64_t k = 0; k < nxt_len; k++) {
                cur[k] = nxt[k];
            }
            cur_len = nxt_len;
        }
        gen_box = gen;
        return false;
    }
};

int main() {
    NfaPool nfa;

    constexpr std::array<std::string_view, 6> patterns = {
        "ab+c", "(a|ab)*cd", "x..y*z", "(foo|bar)+baz", "a(b|c)+d?", "k(m|n)*p+q"
    };
    for (std::string_view pat : patterns) {
        nfa.compile_pattern(pat);
    }

    constexpr std::array<std::string_view, 30> tokens = {
        "ab", "bc", "cd", "foo", "bar", "baz", "xyz", "x12y", "yz", "kmpq",
        "knppq", "abc", "abbc", "abd", "acd", "a", "b", "c", "d", "x",
        "y", "z", "k", "m", "n", "p", "q", "0", "_", "-"
    };

    int64_t n_st = static_cast<int64_t>(nfa.st_kind.size());
    std::vector<int64_t> vis(n_st, 0);
    std::vector<int64_t> cur(n_st, 0);
    std::vector<int64_t> nxt(n_st, 0);
    std::vector<int64_t> stk(n_st * 2, 0);
    int64_t gen_box = 0;
    std::array<int64_t, 256> line{};

    int64_t rng = 2463534242LL;
    int64_t matches = 0;
    int64_t weighted = 0;
    for (int64_t li = 0; li < 6000; li++) {
        rng = (rng * 1103515245 + 12345) & 2147483647;
        int64_t n_tok = 8 + (rng % 10);
        int64_t tlen = 0;
        for (int64_t ti = 0; ti < n_tok; ti++) {
            rng = (rng * 1103515245 + 12345) & 2147483647;
            int64_t idx = rng % 30;
            for (unsigned char ch : tokens[idx]) {
                line[tlen++] = static_cast<int64_t>(ch);
            }
        }
        for (int64_t pi = 0; pi < 6; pi++) {
            if (nfa.search(nfa.start_st[pi], nfa.match_st[pi], line.data(), tlen,
                           vis.data(), gen_box, cur.data(), nxt.data(), stk.data())) {
                matches += 1;
                weighted = (weighted + (li + 1) * (pi + 1)) % 1000000007;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(matches), static_cast<long long>(weighted));
    return 0;
}
