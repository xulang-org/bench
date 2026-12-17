#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>

namespace {

constexpr int64_t MOD_V = 1000000007LL;
constexpr int64_t MASK30 = 1073741823LL;
constexpr int64_t BASE30 = 1073741824LL;

struct Compiler {
    std::array<int, 128> tk{};
    std::array<int64_t, 128> tv{};
    int tlen = 0;
    int pos = 0;
    std::array<int, 128> code{};
    std::array<int64_t, 128> imm{};
    int clen = 0;

    void lex_expr(std::string_view s) {
        tlen = 0;
        int i = 0;
        int n = static_cast<int>(s.size());
        while (i < n) {
            unsigned char b = static_cast<unsigned char>(s[i]);
            if (b == 32) {
                i++;
            } else if (b >= 48 && b <= 57) {
                int64_t v = 0;
                while (i < n && s[i] >= 48 && s[i] <= 57) {
                    v = (v * 10LL + static_cast<int64_t>(s[i] - 48)) & MASK30;
                    i++;
                }
                tk[tlen] = 1;
                tv[tlen] = v;
                tlen++;
            } else {
                int kind = 15;
                if (b == 120) kind = 2;
                else if (b == 121) kind = 3;
                else if (b == 122) kind = 4;
                else if (b == 43) kind = 5;
                else if (b == 45) kind = 6;
                else if (b == 42) kind = 7;
                else if (b == 47) kind = 8;
                else if (b == 37) kind = 9;
                else if (b == 38) kind = 10;
                else if (b == 124) kind = 11;
                else if (b == 94) kind = 12;
                else if (b == 126) kind = 13;
                else if (b == 40) kind = 14;
                tk[tlen] = kind;
                tv[tlen] = 0;
                tlen++;
                i++;
            }
        }
        tk[tlen] = 0;
        tv[tlen] = 0;
        tlen++;
        pos = 0;
        clen = 0;
    }

    void emit(int op, int64_t val) {
        code[clen] = op;
        imm[clen] = val;
        clen++;
    }

    void parse_prim() {
        int t = tk[pos];
        if (t == 1) {
            emit(1, tv[pos]);
            pos++;
        } else if (t == 2 || t == 3 || t == 4) {
            emit(t, 0);
            pos++;
        } else {
            pos++;
            parse_or();
            pos++;
        }
    }

    void parse_unary() {
        int t = tk[pos];
        if (t == 6) {
            pos++;
            parse_unary();
            emit(13, 0);
        } else if (t == 13) {
            pos++;
            parse_unary();
            emit(14, 0);
        } else {
            parse_prim();
        }
    }

    void parse_mul() {
        parse_unary();
        while (tk[pos] == 7 || tk[pos] == 8 || tk[pos] == 9) {
            int op = tk[pos++];
            parse_unary();
            emit(op, 0);
        }
    }

    void parse_add() {
        parse_mul();
        while (tk[pos] == 5 || tk[pos] == 6) {
            int op = tk[pos++];
            parse_mul();
            emit(op, 0);
        }
    }

    void parse_and() {
        parse_add();
        while (tk[pos] == 10) {
            pos++;
            parse_add();
            emit(10, 0);
        }
    }

    void parse_xor() {
        parse_and();
        while (tk[pos] == 12) {
            pos++;
            parse_and();
            emit(12, 0);
        }
    }

    void parse_or() {
        parse_xor();
        while (tk[pos] == 11) {
            pos++;
            parse_xor();
            emit(11, 0);
        }
    }
};

}  // namespace

int main() {
    constexpr std::array<std::string_view, 16> exprs = {
        "((x + y) * (z + 7) - (x ^ y)) / ((z & 15) + 1) + (x % 97)",
        "(~x & 65535) + ((y * 13 + z) ^ (x + y + z)) - (y / 3)",
        "((x * 3 + y * 5 + z * 7) ^ (x * 11 - y)) + ((z | 255) & (x + 1023))",
        "-(x - y) + (z * (x & 255) + (y % 31)) ^ (~z & 4095)",
        "(((x + 17) * (y + 29)) % 65521) + ((z ^ (x + y)) / ((x & 7) + 1))",
        "((x | y) & (y | z) & (z | x)) + ((x ^ y ^ z) * 19) - (z % 17)",
        "(x + (y + (z + (x * 3 + (y * 5 - z))))) & 1048575",
        "((x / 5 + y / 7 + z / 11) * (x % 13 + y % 17 + 1)) ^ (x + z)",
        "((~x & 1023) * (~y & 1023) + (~z & 1023)) % 1000003",
        "(((x ^ 12345) + (y ^ 6789)) * 7) / ((z % 23) + 2) + (y & 511)",
        "(x * (y & 63) - y * (z & 63) + z * (x & 63)) ^ ((x + y) | z)",
        "((x + y + z) * (x + y + z)) / (x % 29 + y % 31 + 3) + (~(x & y) & 8191)",
        "(((x & 4095) + 1) * ((y & 4095) + 3) + ((z & 4095) + 5)) ^ (x * 17)",
        "((x - (y - (z - x))) + (y * 9 - z * 5)) % 99991 + (x & z)",
        "((x | 85) ^ (y | 170) ^ (z | 51)) + ((x + y) * 23) / ((y & 31) + 1)",
        "((((x + 3) * 5 - y) ^ (z + 11)) + ((y + 7) * (z & 127))) % 524287"
    };

    Compiler comp;
    std::array<int64_t, 32> st{};
    int64_t total_insts = 0;
    int64_t ck = 0;

    uint64_t rng = 112233445ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    for (int rnd = 0; rnd < 160; rnd++) {
        for (int ei = 0; ei < 16; ei++) {
            comp.lex_expr(exprs[ei]);
            comp.parse_or();
            comp.emit(0, 0);

            for (int run_i = 0; run_i < 100; run_i++) {
                int64_t x = next_rng() & 65535LL;
                int64_t y = next_rng() & 65535LL;
                int64_t z = next_rng() & 65535LL;

                int sp = 0;
                int ip = 0;
                int64_t steps = 0;
                while (true) {
                    int op = comp.code[ip];
                    if (op == 0) break;
                    steps++;
                    if (op == 1) {
                        st[sp++] = comp.imm[ip];
                    } else if (op == 2) {
                        st[sp++] = x;
                    } else if (op == 3) {
                        st[sp++] = y;
                    } else if (op == 4) {
                        st[sp++] = z;
                    } else if (op == 5) {
                        sp--;
                        st[sp - 1] = (st[sp - 1] + st[sp]) & MASK30;
                    } else if (op == 6) {
                        sp--;
                        st[sp - 1] = (st[sp - 1] - st[sp] + BASE30) & MASK30;
                    } else if (op == 7) {
                        sp--;
                        st[sp - 1] = ((st[sp - 1] & 32767LL) * (st[sp] & 32767LL)) & MASK30;
                    } else if (op == 8) {
                        sp--;
                        st[sp - 1] = st[sp - 1] / (st[sp] + 1LL);
                    } else if (op == 9) {
                        sp--;
                        st[sp - 1] = st[sp - 1] % (st[sp] + 1LL);
                    } else if (op == 10) {
                        sp--;
                        st[sp - 1] = st[sp - 1] & st[sp];
                    } else if (op == 11) {
                        sp--;
                        st[sp - 1] = st[sp - 1] | st[sp];
                    } else if (op == 12) {
                        sp--;
                        st[sp - 1] = st[sp - 1] ^ st[sp];
                    } else if (op == 13) {
                        st[sp - 1] = (BASE30 - st[sp - 1]) & MASK30;
                    } else {
                        st[sp - 1] = st[sp - 1] ^ MASK30;
                    }
                    ip++;
                }
                total_insts += steps;
                ck = (ck * 31LL + st[sp - 1]) % MOD_V;
            }
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_insts), static_cast<long long>(ck));
    return 0;
}
