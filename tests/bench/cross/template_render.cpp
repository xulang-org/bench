#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

std::vector<int64_t> to_bytes(std::string_view s) {
    std::vector<int64_t> v;
    v.reserve(s.size());
    for (unsigned char c : s) {
        v.push_back(static_cast<int64_t>(c));
    }
    return v;
}

void emit_raw(std::vector<int64_t>& out, const int64_t* s, int start, int ln) {
    for (int i = 0; i < ln; i++) out.push_back(s[start + i]);
}

void emit_esc(std::vector<int64_t>& out, const std::vector<int64_t>& s) {
    for (int64_t ch : s) {
        if (ch == 38) { out.push_back(38); out.push_back(97); out.push_back(109); out.push_back(112); out.push_back(59); }
        else if (ch == 60) { out.push_back(38); out.push_back(108); out.push_back(116); out.push_back(59); }
        else if (ch == 62) { out.push_back(38); out.push_back(103); out.push_back(116); out.push_back(59); }
        else if (ch == 34) { out.push_back(38); out.push_back(113); out.push_back(117); out.push_back(111); out.push_back(116); out.push_back(59); }
        else if (ch == 39) { out.push_back(38); out.push_back(35); out.push_back(51); out.push_back(57); out.push_back(59); }
        else out.push_back(ch);
    }
}

bool match_bytes(const int64_t* src, int s, int e, std::string_view pat) {
    int a = s;
    int b = e;
    while (a < b && (src[a] == 32 || src[a] == 9)) a++;
    while (b > a && (src[b - 1] == 32 || src[b - 1] == 9)) b--;
    int plen = static_cast<int>(pat.size());
    if (b - a != plen) return false;
    for (int i = 0; i < plen; i++) {
        if (src[a + i] != static_cast<int64_t>(static_cast<unsigned char>(pat[i]))) return false;
    }
    return true;
}

int var_id(const int64_t* src, int s, int e) {
    if (match_bytes(src, s, e, "title")) return 0;
    if (match_bytes(src, s, e, "badge")) return 1;
    if (match_bytes(src, s, e, "name")) return 2;
    if (match_bytes(src, s, e, "desc")) return 3;
    return -1;
}

}  // namespace

int main() {
    const std::vector<int64_t> tmpl = to_bytes(
        "<div class=\"card\"><h1>{{title}}</h1>{{{badge}}}<ul>{%for item%}<li class=\"{%if featured%}hot{%else%}std{%endif%}\"><span>{{name}}</span><em>{{desc}}</em></li>{%endfor%}</ul></div>");
    const int tlen = static_cast<int>(tmpl.size());

    const std::array<std::vector<int64_t>, 4> titles = {
        to_bytes("Xu <Fast> & Safe"), to_bytes("Bench \"Suite\" 'v1'"),
        to_bytes("Release & Notes <2026>"), to_bytes("Core / Engine"),
    };
    const std::array<std::vector<int64_t>, 4> badges = {
        to_bytes("<b>PRO</b>"), to_bytes("<i>LTS</i>"), to_bytes("<span>NEW</span>"), to_bytes("<b>OK</b>"),
    };
    const std::array<std::vector<int64_t>, 8> names = {
        to_bytes("Item <alpha> & 1"), to_bytes("Widget \"beta\""), to_bytes("Node 'gamma' > 0"), to_bytes("Cache & Pool"),
        to_bytes("Router <v2>"), to_bytes("Codec \"lz4\""), to_bytes("Parser 'ast'"), to_bytes("Engine <core>"),
    };
    const std::array<std::vector<int64_t>, 4> descs = {
        to_bytes("a < b && c > d"), to_bytes("quote \"here\" & 'there'"),
        to_bytes("plain fast path"), to_bytes("x & y < z"),
    };

    std::array<int, 64> op_kind{};
    std::array<int, 64> op_a{};
    std::array<int, 64> op_b{};
    std::array<int, 8> for_stack{};
    std::array<int, 8> if_stack{};
    std::array<int, 8> else_stack{};
    std::vector<int64_t> out;
    out.reserve(2048);

    int64_t total_bytes = 0;
    int64_t ck = 0;
    for (int rnd = 0; rnd < 400; rnd++) {
        int n_ops = 0, for_sp = 0, if_sp = 0, pos = 0;
        while (pos < tlen) {
            int np = pos;
            while (np + 1 < tlen && !(tmpl[np] == 123 && (tmpl[np + 1] == 123 || tmpl[np + 1] == 37))) np++;
            if (np + 1 >= tlen) np = tlen;
            if (np > pos) {
                op_kind[n_ops] = 0;
                op_a[n_ops] = pos;
                op_b[n_ops] = np - pos;
                n_ops++;
                pos = np;
            }
            if (pos >= tlen) break;
            if (tmpl[pos + 1] == 123) {
                if (pos + 2 < tlen && tmpl[pos + 2] == 123) {
                    int end = pos + 3;
                    while (!(tmpl[end] == 125 && tmpl[end + 1] == 125 && tmpl[end + 2] == 125)) end++;
                    op_kind[n_ops] = 2;
                    op_a[n_ops] = var_id(tmpl.data(), pos + 3, end);
                    op_b[n_ops] = 0;
                    n_ops++;
                    pos = end + 3;
                } else {
                    int end = pos + 2;
                    while (!(tmpl[end] == 125 && tmpl[end + 1] == 125)) end++;
                    op_kind[n_ops] = 1;
                    op_a[n_ops] = var_id(tmpl.data(), pos + 2, end);
                    op_b[n_ops] = 0;
                    n_ops++;
                    pos = end + 2;
                }
            } else {
                int end = pos + 2;
                while (!(tmpl[end] == 37 && tmpl[end + 1] == 125)) end++;
                int ts = pos + 2;
                if (match_bytes(tmpl.data(), ts, end, "for item")) {
                    for_stack[for_sp++] = n_ops;
                    op_kind[n_ops] = 3; op_a[n_ops] = 0; op_b[n_ops] = 0; n_ops++;
                } else if (match_bytes(tmpl.data(), ts, end, "endfor")) {
                    int fidx = for_stack[--for_sp];
                    op_kind[n_ops] = 4; op_a[n_ops] = fidx + 1; op_b[n_ops] = 0; n_ops++;
                    op_a[fidx] = n_ops;
                } else if (match_bytes(tmpl.data(), ts, end, "if featured")) {
                    if_stack[if_sp] = n_ops;
                    else_stack[if_sp] = -1;
                    if_sp++;
                    op_kind[n_ops] = 5; op_a[n_ops] = 0; op_b[n_ops] = 0; n_ops++;
                } else if (match_bytes(tmpl.data(), ts, end, "else")) {
                    int eidx = n_ops;
                    op_kind[n_ops] = 6; op_a[n_ops] = 0; op_b[n_ops] = 0; n_ops++;
                    int iidx = if_stack[if_sp - 1];
                    op_a[iidx] = eidx + 1;
                    else_stack[if_sp - 1] = eidx;
                } else if (match_bytes(tmpl.data(), ts, end, "endif")) {
                    if_sp--;
                    int iidx = if_stack[if_sp];
                    int eidx = else_stack[if_sp];
                    if (eidx >= 0) op_a[eidx] = n_ops;
                    else op_a[iidx] = n_ops;
                    op_kind[n_ops] = 7; op_a[n_ops] = 0; op_b[n_ops] = 0; n_ops++;
                }
                pos = end + 2;
            }
        }

        for (int page = 0; page < 25; page++) {
            const auto& title_v = titles[(rnd + page) & 3];
            const auto& badge_v = badges[(rnd * 3 + page) & 3];
            out.clear();
            int pc = 0, item_idx = 0, item_cnt = 12;
            while (pc < n_ops) {
                int op = op_kind[pc];
                int a = op_a[pc];
                if (op == 0) {
                    emit_raw(out, tmpl.data(), a, op_b[pc]);
                    pc++;
                } else if (op == 1) {
                    if (a == 0) emit_esc(out, title_v);
                    else if (a == 2) emit_esc(out, names[(page + item_idx + rnd) & 7]);
                    else if (a == 3) emit_esc(out, descs[(page * 3 + item_idx + rnd) & 3]);
                    pc++;
                } else if (op == 2) {
                    if (a == 1) emit_raw(out, badge_v.data(), 0, static_cast<int>(badge_v.size()));
                    pc++;
                } else if (op == 3) {
                    if (item_cnt == 0) pc = a;
                    else { item_idx = 0; pc++; }
                } else if (op == 4) {
                    item_idx++;
                    if (item_idx < item_cnt) pc = a;
                    else pc++;
                } else if (op == 5) {
                    if (((rnd + page + item_idx) % 3) == 0) pc++;
                    else pc = a;
                } else if (op == 6) {
                    pc = a;
                } else {
                    pc++;
                }
            }
            total_bytes += static_cast<int64_t>(out.size());
            int64_t h = 0;
            for (int64_t v : out) h = (h * 131 + v) % MOD_V;
            ck = (ck * 31 + h) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_bytes), static_cast<long long>(ck));
    return 0;
}
