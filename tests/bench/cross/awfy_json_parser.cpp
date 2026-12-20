#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

static void push_str(std::vector<int64_t>& buf, std::string_view s) {
    for (unsigned char ch : s) {
        buf.push_back(static_cast<int64_t>(ch));
    }
}

static void push_int(std::vector<int64_t>& buf, int64_t x) {
    if (x < 0) {
        buf.push_back(45);
        x = -x;
    }
    if (x == 0) {
        buf.push_back(48);
        return;
    }
    int64_t digs[32];
    int64_t dc = 0;
    while (x > 0) {
        digs[dc++] = 48 + (x % 10);
        x /= 10;
    }
    for (int64_t i = dc - 1; i >= 0; i--) {
        buf.push_back(digs[i]);
    }
}

static std::vector<int64_t> build_json_payload() {
    std::vector<int64_t> buf;
    buf.reserve(8192);
    push_str(buf, "{\"meta\":{\"id\":1000,\"active\":true,\"deleted\":false,\"note\":null,\"ratio\":-12.375e2},\"records\":[");
    for (int64_t r = 0; r < 48; r++) {
        if (r > 0) {
            buf.push_back(44);
        }
        int64_t v0 = (r * 37 + 11) % 997 - 400;
        int64_t v1 = (r * 53 + 7) % 503;
        int64_t v2 = -(r * 19 + 3);
        int64_t v3 = r * 7 + 1;
        push_str(buf, "{\"id\":");
        push_int(buf, r);
        push_str(buf, ",\"name\":\"item_");
        push_int(buf, r);
        buf.push_back(92);
        buf.push_back(34);
        buf.push_back(118);
        buf.push_back(92);
        buf.push_back(92);
        buf.push_back(110);
        buf.push_back(34);
        if (r % 2 == 0) {
            push_str(buf, ",\"ok\":true,\"err\":null,\"vals\":[");
        } else {
            push_str(buf, ",\"ok\":false,\"err\":null,\"vals\":[");
        }
        push_int(buf, v0);
        buf.push_back(44);
        push_int(buf, v1);
        buf.push_back(46);
        buf.push_back(48 + (r % 10));
        buf.push_back(44);
        push_int(buf, v2);
        push_str(buf, "e1,");
        push_int(buf, v3);
        push_str(buf, "],\"cfg\":{\"a\":");
        push_int(buf, r * 3 + 1);
        push_str(buf, ",\"b\":\"tag_");
        buf.push_back(48 + (r % 7));
        push_str(buf, "\",\"c\":[true,false,null]}}");
    }
    push_str(buf, "]}");
    return buf;
}

struct JsonParser {
    const int64_t* buf;
    int64_t pos = 0;
    int64_t n;
    std::vector<int64_t> kind;
    std::vector<int64_t> val;
    std::vector<int64_t> first_child;
    std::vector<int64_t> next_sib;

    JsonParser(const int64_t* b, int64_t len) : buf(b), n(len) {
        kind.reserve(1024);
        val.reserve(1024);
        first_child.reserve(1024);
        next_sib.reserve(1024);
    }

    int64_t new_node(int64_t k, int64_t v) {
        int64_t idx = static_cast<int64_t>(kind.size());
        kind.push_back(k);
        val.push_back(v);
        first_child.push_back(-1);
        next_sib.push_back(-1);
        return idx;
    }

    void skip_ws() {
        while (pos < n) {
            int64_t c = buf[pos];
            if (c == 32 || c == 9 || c == 10 || c == 13) {
                pos += 1;
            } else {
                break;
            }
        }
    }

    int64_t parse_string_hash() {
        pos += 1;
        int64_t h = 0;
        while (pos < n) {
            int64_t c = buf[pos++];
            if (c == 34) {
                return h;
            }
            if (c == 92) {
                if (pos < n) {
                    int64_t ec = buf[pos++];
                    h = (h * 131 + ec + 256) % 1000000007;
                }
            } else {
                h = (h * 131 + c) % 1000000007;
            }
        }
        return h;
    }

    int64_t parse_number_hash() {
        int64_t h = 0;
        if (pos < n && buf[pos] == 45) {
            h = 45;
            pos += 1;
        }
        while (pos < n && buf[pos] >= 48 && buf[pos] <= 57) {
            h = (h * 131 + buf[pos++]) % 1000000007;
        }
        if (pos < n && buf[pos] == 46) {
            h = (h * 131 + 46) % 1000000007;
            pos += 1;
            while (pos < n && buf[pos] >= 48 && buf[pos] <= 57) {
                h = (h * 131 + buf[pos++]) % 1000000007;
            }
        }
        if (pos < n && (buf[pos] == 101 || buf[pos] == 69)) {
            h = (h * 131 + 101) % 1000000007;
            pos += 1;
            if (pos < n && (buf[pos] == 43 || buf[pos] == 45)) {
                h = (h * 131 + buf[pos++]) % 1000000007;
            }
            while (pos < n && buf[pos] >= 48 && buf[pos] <= 57) {
                h = (h * 131 + buf[pos++]) % 1000000007;
            }
        }
        return h;
    }

    int64_t parse_val() {
        skip_ws();
        int64_t c = buf[pos];
        if (c == 123) {
            pos += 1;
            int64_t node = new_node(6, 0);
            skip_ws();
            if (pos < n && buf[pos] == 125) {
                pos += 1;
                return node;
            }
            int64_t tail = -1;
            int64_t cnt = 0;
            while (pos < n) {
                skip_ws();
                int64_t kh = parse_string_hash();
                skip_ws();
                pos += 1;
                int64_t child = parse_val();
                val[node] = (val[node] * 31 + kh) % 1000000007;
                if (tail == -1) {
                    first_child[node] = child;
                } else {
                    next_sib[tail] = child;
                }
                tail = child;
                cnt += 1;
                skip_ws();
                if (pos < n && buf[pos] == 44) {
                    pos += 1;
                } else {
                    pos += 1;
                    break;
                }
            }
            val[node] = (val[node] * 31 + cnt) % 1000000007;
            return node;
        } else if (c == 91) {
            pos += 1;
            int64_t node = new_node(5, 0);
            skip_ws();
            if (pos < n && buf[pos] == 93) {
                pos += 1;
                return node;
            }
            int64_t tail = -1;
            int64_t cnt = 0;
            while (pos < n) {
                int64_t child = parse_val();
                if (tail == -1) {
                    first_child[node] = child;
                } else {
                    next_sib[tail] = child;
                }
                tail = child;
                cnt += 1;
                skip_ws();
                if (pos < n && buf[pos] == 44) {
                    pos += 1;
                } else {
                    pos += 1;
                    break;
                }
            }
            val[node] = cnt;
            return node;
        } else if (c == 34) {
            return new_node(4, parse_string_hash());
        } else if (c == 116) {
            pos += 4;
            return new_node(2, 1);
        } else if (c == 102) {
            pos += 5;
            return new_node(2, 0);
        } else if (c == 110) {
            pos += 4;
            return new_node(1, 0);
        } else {
            return new_node(3, parse_number_hash());
        }
    }

    int64_t walk(int64_t u) const {
        int64_t h = (kind[u] * 1000003 + val[u]) % 1000000007;
        int64_t ch = first_child[u];
        while (ch != -1) {
            h = (h * 31 + walk(ch)) % 1000000007;
            ch = next_sib[ch];
        }
        return h;
    }
};

int main() {
    std::vector<int64_t> buf = build_json_payload();
    int64_t tot_nodes = 0;
    int64_t tot_hash = 0;
    for (int64_t r = 0; r < 400; r++) {
        int64_t v = 1000 + r;
        buf[14] = 48 + (v / 1000) % 10;
        buf[15] = 48 + (v / 100) % 10;
        buf[16] = 48 + (v / 10) % 10;
        buf[17] = 48 + v % 10;
        JsonParser p(buf.data(), static_cast<int64_t>(buf.size()));
        int64_t root = p.parse_val();
        tot_nodes += static_cast<int64_t>(p.kind.size());
        tot_hash = (tot_hash + p.walk(root)) % 1000000007;
    }
    std::printf("%lld\n%lld\n", static_cast<long long>(tot_nodes), static_cast<long long>(tot_hash));
    return 0;
}
