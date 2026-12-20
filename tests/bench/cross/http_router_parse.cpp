#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

void push_str(std::vector<int64_t>& v, std::string_view s) {
    for (unsigned char c : s) {
        v.push_back(static_cast<int64_t>(c));
    }
}

void push_int(std::vector<int64_t>& v, int64_t x) {
    if (x < 0) {
        v.push_back(45);
        x = -x;
    }
    if (x == 0) {
        v.push_back(48);
        return;
    }
    std::array<int64_t, 24> digs{};
    int dc = 0;
    while (x > 0) {
        digs[dc++] = 48 + (x % 10);
        x /= 10;
    }
    for (int i = dc - 1; i >= 0; i--) {
        v.push_back(digs[i]);
    }
}

int64_t hex_val(int64_t b) {
    if (b >= 48 && b <= 57) return b - 48;
    if (b >= 65 && b <= 70) return b - 55;
    if (b >= 97 && b <= 102) return b - 87;
    return -1;
}

int64_t decode_pct_hash(const int64_t* buf, int start, int end) {
    int64_t h = 0;
    int i = start;
    while (i < end) {
        int64_t b = buf[i];
        int64_t ch = b;
        if (b == 43) {
            ch = 32;
            i++;
        } else if (b == 37 && i + 2 < end) {
            int64_t hi = hex_val(buf[i + 1]);
            int64_t lo = hex_val(buf[i + 2]);
            if (hi >= 0 && lo >= 0) {
                ch = (hi << 4) | lo;
                i += 3;
            } else {
                i++;
            }
        } else {
            i++;
        }
        h = (h * 131 + ch) % MOD_V;
    }
    return h;
}

bool eq_slice_str(const int64_t* pool, int off, int ln, std::string_view s) {
    if (ln != static_cast<int>(s.size())) return false;
    for (int i = 0; i < ln; i++) {
        if (pool[off + i] != static_cast<int64_t>(static_cast<unsigned char>(s[i]))) return false;
    }
    return true;
}

bool eq_buf_pool(const int64_t* buf, int s, int ln, const int64_t* pool, int off, int plen) {
    if (ln != plen) return false;
    for (int i = 0; i < ln; i++) {
        if (buf[s + i] != pool[off + i]) return false;
    }
    return true;
}

bool match_lower_key(const int64_t* buf, int s, int e, std::string_view target) {
    int tlen = static_cast<int>(target.size());
    if (e - s != tlen) return false;
    for (int i = 0; i < tlen; i++) {
        int64_t c = buf[s + i];
        if (c >= 65 && c <= 90) c += 32;
        if (c != static_cast<int64_t>(static_cast<unsigned char>(target[i]))) return false;
    }
    return true;
}

struct TrieRouter {
    std::array<int, 64> node_edge_head{};
    std::array<int, 64> node_param{};
    std::array<int, 64> node_wild{};
    std::array<int, 64 * 5> node_routes{};
    int node_cnt = 0;
    std::array<int, 64> edge_off{};
    std::array<int, 64> edge_len{};
    std::array<int, 64> edge_child{};
    std::array<int, 64> edge_next{};
    int edge_cnt = 0;
    std::array<int64_t, 512> seg_pool{};
    int pool_len = 0;

    TrieRouter() {
        new_node();
    }

    int new_node() {
        int idx = node_cnt++;
        node_edge_head[idx] = -1;
        node_param[idx] = -1;
        node_wild[idx] = -1;
        for (int m = 0; m < 5; m++) node_routes[idx * 5 + m] = 0;
        return idx;
    }

    void add_route(int method, std::initializer_list<std::string_view> pat, int rid) {
        int cur = 0;
        for (std::string_view seg : pat) {
            if (seg == "*") {
                if (node_wild[cur] < 0) node_wild[cur] = new_node();
                cur = node_wild[cur];
            } else if (!seg.empty() && seg[0] == ':') {
                if (node_param[cur] < 0) node_param[cur] = new_node();
                cur = node_param[cur];
            } else {
                int e = node_edge_head[cur];
                int found = -1;
                while (e >= 0) {
                    if (eq_slice_str(seg_pool.data(), edge_off[e], edge_len[e], seg)) {
                        found = e;
                        break;
                    }
                    e = edge_next[e];
                }
                if (found >= 0) {
                    cur = edge_child[found];
                } else {
                    int nxt = new_node();
                    int off = pool_len;
                    int slen = static_cast<int>(seg.size());
                    for (int j = 0; j < slen; j++) {
                        seg_pool[pool_len++] = static_cast<int64_t>(static_cast<unsigned char>(seg[j]));
                    }
                    int ei = edge_cnt++;
                    edge_off[ei] = off;
                    edge_len[ei] = slen;
                    edge_child[ei] = nxt;
                    edge_next[ei] = node_edge_head[cur];
                    node_edge_head[cur] = ei;
                    cur = nxt;
                }
            }
        }
        node_routes[cur * 5 + method] = rid;
    }
};

}  // namespace

int main() {
    TrieRouter rt;
    rt.add_route(1, {"health"}, 1);
    rt.add_route(1, {"metrics"}, 2);
    rt.add_route(1, {"api", "v1", "users", ":id"}, 3);
    rt.add_route(2, {"api", "v1", "users"}, 4);
    rt.add_route(1, {"api", "v1", "users", ":id", "posts", ":pid"}, 5);
    rt.add_route(4, {"api", "v1", "users", ":id", "posts", ":pid"}, 6);
    rt.add_route(1, {"api", "v1", "orders", ":oid", "items"}, 7);
    rt.add_route(3, {"api", "v1", "orders", ":oid", "status"}, 8);
    rt.add_route(1, {"api", "v1", "orgs", ":org", "repos", ":repo", "issues", ":num"}, 9);
    rt.add_route(2, {"api", "v1", "orgs", ":org", "repos", ":repo", "issues"}, 10);
    rt.add_route(1, {"api", "v2", "search"}, 11);
    rt.add_route(1, {"static", "*"}, 12);

    constexpr std::array<std::string_view, 8> users = {
        "alice", "bob42", "charlie", "dana_9", "eve", "frank01", "grace", "heidi"};
    constexpr std::array<std::string_view, 4> orgs = {"xulang", "acme", "nebula", "kernel"};
    constexpr std::array<std::string_view, 5> repos = {"xu", "bench", "runtime", "stdlib", "docs"};
    constexpr std::array<std::string_view, 6> queries = {
        "page=2&limit=50&q=hello+world%21",
        "sort=desc&filter=open%2Factive&tag=v1%2E0",
        "q=%41%42%43+test%20case&offset=100",
        "",
        "lang=zh%2DCN&mode=fast&debug=1",
        "path=%2Fusr%2Fbin&retry=3",
    };

    std::vector<int64_t> req_buf;
    req_buf.reserve(65536);
    std::array<int, 240> req_off{};
    std::array<int, 240> req_len{};
    uint64_t rng = 246813579ULL;

    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    for (int i = 0; i < 240; i++) {
        int64_t k = next_rng() % 14;
        std::string_view u = users[next_rng() % 8];
        int64_t pid = 100 + (next_rng() % 900);
        int64_t oid = 10000 + (next_rng() % 90000);
        std::string_view org = orgs[next_rng() % 4];
        std::string_view repo = repos[next_rng() % 5];
        int64_t num = 1 + (next_rng() % 500);
        std::string_view q = queries[next_rng() % 6];
        int64_t cl = next_rng() % 4096;

        int off = static_cast<int>(req_buf.size());
        req_off[i] = off;
        if (k == 0) push_str(req_buf, "GET /health");
        else if (k == 1) push_str(req_buf, "GET /metrics");
        else if (k == 2) { push_str(req_buf, "GET /api/v1/users/"); push_str(req_buf, u); }
        else if (k == 3) push_str(req_buf, "POST /api/v1/users");
        else if (k == 4) { push_str(req_buf, "GET /api/v1/users/"); push_str(req_buf, u); push_str(req_buf, "/posts/"); push_int(req_buf, pid); }
        else if (k == 5) { push_str(req_buf, "DELETE /api/v1/users/"); push_str(req_buf, u); push_str(req_buf, "/posts/"); push_int(req_buf, pid); }
        else if (k == 6) { push_str(req_buf, "GET /api/v1/orders/"); push_int(req_buf, oid); push_str(req_buf, "/items"); }
        else if (k == 7) { push_str(req_buf, "PUT /api/v1/orders/"); push_int(req_buf, oid); push_str(req_buf, "/status"); }
        else if (k == 8) { push_str(req_buf, "GET /api/v1/orgs/"); push_str(req_buf, org); push_str(req_buf, "/repos/"); push_str(req_buf, repo); push_str(req_buf, "/issues/"); push_int(req_buf, num); }
        else if (k == 9) { push_str(req_buf, "POST /api/v1/orgs/"); push_str(req_buf, org); push_str(req_buf, "/repos/"); push_str(req_buf, repo); push_str(req_buf, "/issues"); }
        else if (k == 10) push_str(req_buf, "GET /api/v2/search");
        else if (k == 11) { push_str(req_buf, "GET /static/js/"); push_str(req_buf, repo); push_str(req_buf, "/bundle_"); push_int(req_buf, pid); push_str(req_buf, ".js"); }
        else if (k == 12) { push_str(req_buf, "GET /api/v1/unknown/"); push_str(req_buf, u); push_str(req_buf, "/nope"); }
        else push_str(req_buf, "POST /health");

        if (!q.empty()) {
            req_buf.push_back(63);
            push_str(req_buf, q);
        }
        push_str(req_buf, " HTTP/1.1\r\n");
        if ((i % 3) != 0) push_str(req_buf, "Host: api.xulang.org\r\n");
        else push_str(req_buf, "HOST: api.xulang.org\r\n");
        push_str(req_buf, "User-Agent: xu-bench/1.0\r\n");
        if ((i & 1) == 0) push_str(req_buf, "Content-Length: ");
        else push_str(req_buf, "content-length: ");
        push_int(req_buf, cl);
        push_str(req_buf, "\r\nX-Request-Id: req-");
        push_int(req_buf, i);
        req_buf.push_back(45);
        push_int(req_buf, num);
        push_str(req_buf, "\r\n\r\n");
        req_len[i] = static_cast<int>(req_buf.size()) - off;
    }

    const int64_t* buf = req_buf.data();
    std::array<int, 16> seg_starts{};
    std::array<int, 16> seg_ends{};
    int64_t matched = 0;
    int64_t ck = 0;

    for (int rnd = 0; rnd < 500; rnd++) {
        for (int ri = 0; ri < 240; ri++) {
            int r_start = req_off[ri];
            int r_end = r_start + req_len[ri];
            int sp1 = r_start;
            while (buf[sp1] != 32) sp1++;
            int mlen = sp1 - r_start;
            int64_t mc = 0;
            if (mlen == 3 && buf[r_start] == 71) mc = 1;
            else if (mlen == 4 && buf[r_start] == 80) mc = 2;
            else if (mlen == 3 && buf[r_start] == 80) mc = 3;
            else if (mlen == 6 && buf[r_start] == 68) mc = 4;

            int t_start = sp1 + 1;
            int sp2 = t_start;
            while (buf[sp2] != 32) sp2++;
            int crlf = sp2 + 1;
            while (!(buf[crlf] == 13 && buf[crlf + 1] == 10)) crlf++;
            int qpos = -1;
            for (int p = t_start; p < sp2; p++) {
                if (buf[p] == 63) {
                    qpos = p;
                    break;
                }
            }
            int path_end = qpos >= 0 ? qpos : sp2;
            int n_segs = 0;
            int sp = t_start;
            while (sp < path_end) {
                while (sp < path_end && buf[sp] == 47) sp++;
                if (sp >= path_end) break;
                int se = sp;
                while (se < path_end && buf[se] != 47) se++;
                seg_starts[n_segs] = sp;
                seg_ends[n_segs] = se;
                n_segs++;
                sp = se;
            }

            int pos = crlf + 2;
            int64_t hdr_cnt = 0;
            int64_t content_len = 0;
            int64_t req_id_hash = 0;
            while (pos < r_end) {
                int lend = pos;
                while (lend + 1 < r_end && !(buf[lend] == 13 && buf[lend + 1] == 10)) lend++;
                if (lend == pos) break;
                int col = pos;
                while (col < lend && buf[col] != 58) col++;
                int vs = col + 1;
                while (vs < lend && (buf[vs] == 32 || buf[vs] == 9)) vs++;
                int ve = lend;
                while (ve > vs && (buf[ve - 1] == 32 || buf[ve - 1] == 9)) ve--;
                hdr_cnt++;
                if (match_lower_key(buf, pos, col, "content-length")) {
                    int64_t v = 0;
                    for (int vp = vs; vp < ve; vp++) v = v * 10 + (buf[vp] - 48);
                    content_len = v;
                } else if (match_lower_key(buf, pos, col, "x-request-id")) {
                    for (int vp = vs; vp < ve; vp++) req_id_hash = (req_id_hash * 31 + buf[vp]) % MOD_V;
                }
                pos = lend + 2;
            }

            int cur = 0;
            int sj = 0;
            bool dead = false;
            int64_t ph = 0;
            while (sj < n_segs) {
                int ss = seg_starts[sj];
                int sln = seg_ends[sj] - ss;
                int e = rt.node_edge_head[cur];
                int nxt = -1;
                while (e >= 0) {
                    if (eq_buf_pool(buf, ss, sln, rt.seg_pool.data(), rt.edge_off[e], rt.edge_len[e])) {
                        nxt = rt.edge_child[e];
                        break;
                    }
                    e = rt.edge_next[e];
                }
                if (nxt >= 0) {
                    cur = nxt;
                    sj++;
                } else if (rt.node_param[cur] >= 0) {
                    int ce = ss + sln;
                    for (int cp = ss; cp < ce; cp++) ph = (ph * 131 + buf[cp]) % MOD_V;
                    cur = rt.node_param[cur];
                    sj++;
                } else if (rt.node_wild[cur] >= 0) {
                    while (sj < n_segs) {
                        int ce = seg_ends[sj];
                        for (int cp = seg_starts[sj]; cp < ce; cp++) ph = (ph * 131 + buf[cp]) % MOD_V;
                        sj++;
                    }
                    cur = rt.node_wild[cur];
                    break;
                } else {
                    dead = true;
                    break;
                }
            }
            int64_t route_id = 0;
            int64_t param_hash = 0;
            if (!dead) {
                int rid = rt.node_routes[cur * 5 + static_cast<int>(mc)];
                if (rid > 0) {
                    route_id = rid;
                    param_hash = ph;
                }
            }
            int64_t q_hash = 0;
            if (qpos >= 0 && qpos + 1 < sp2) {
                int qp = qpos + 1;
                while (qp < sp2) {
                    int qe = qp;
                    while (qe < sp2 && buf[qe] != 38) qe++;
                    int eq = -1;
                    for (int qt = qp; qt < qe; qt++) {
                        if (buf[qt] == 61) {
                            eq = qt;
                            break;
                        }
                    }
                    if (eq >= 0) {
                        int64_t kh = decode_pct_hash(buf, qp, eq);
                        int64_t vh = decode_pct_hash(buf, eq + 1, qe);
                        q_hash = (q_hash * 257 + kh * 17 + vh) % MOD_V;
                    } else {
                        q_hash = (q_hash * 257 + decode_pct_hash(buf, qp, qe)) % MOD_V;
                    }
                    qp = qe + 1;
                }
            }
            if (route_id > 0) matched++;
            int64_t row = (route_id * 1000003LL + mc * 97 + param_hash * 7 + q_hash * 13 +
                           content_len * 3 + hdr_cnt * 19 + req_id_hash) %
                          MOD_V;
            ck = (ck * 31 + row) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(matched), static_cast<long long>(ck));
    return 0;
}
