#include <array>
#include <cstdint>
#include <cstdio>
#include <string_view>
#include <vector>

namespace {

constexpr int64_t MOD_V = 1000000007LL;

void put_uvarint(std::vector<int64_t>& buf, int64_t val) {
    uint64_t v = static_cast<uint64_t>(val);
    while (v >= 128ULL) {
        buf.push_back(static_cast<int64_t>((v & 127ULL) | 128ULL));
        v >>= 7;
    }
    buf.push_back(static_cast<int64_t>(v & 127ULL));
}

int64_t zigzag_enc(int64_t v) {
    if (v >= 0) return static_cast<int64_t>(static_cast<uint64_t>(v) << 1);
    return static_cast<int64_t>((static_cast<uint64_t>(-v) << 1) - 1ULL);
}

int64_t zigzag_dec(int64_t u) {
    uint64_t uu = static_cast<uint64_t>(u);
    if ((uu & 1ULL) == 0ULL) return static_cast<int64_t>(uu >> 1);
    return -static_cast<int64_t>((uu >> 1) + 1ULL);
}

void push_str_bytes(std::vector<int64_t>& buf, std::string_view s) {
    for (unsigned char c : s) {
        buf.push_back(static_cast<int64_t>(c));
    }
}

int64_t read_uvarint(const int64_t* bd, int& pos) {
    uint64_t val = 0;
    int sh = 0;
    for (;;) {
        uint64_t b = static_cast<uint64_t>(bd[pos++]);
        val |= (b & 127ULL) << sh;
        if ((b & 128ULL) == 0ULL) break;
        sh += 7;
    }
    return static_cast<int64_t>(val);
}

}  // namespace

int main() {
    constexpr std::array<std::string_view, 8> symbols = {
        "BTC-USD", "ETH-EUR", "SOL-JPY", "XU-USD", "NVDA", "AAPL", "GOOG", "MSFT"};
    constexpr std::array<std::string_view, 8> tags = {
        "fast", "batch", "edge", "core", "prod", "canary", "blue", "green"};

    std::vector<int64_t> buf;
    buf.reserve(32768);
    std::vector<int64_t> meta;
    meta.reserve(64);
    std::vector<int64_t> packed;
    packed.reserve(32);
    std::vector<int64_t> msg;
    msg.reserve(128);
    std::array<int64_t, 8> qs{};

    uint64_t rng = 314159265ULL;
    auto next_rng = [&rng]() -> int64_t {
        rng = (rng * 1103515245ULL + 12345ULL) & 2147483647ULL;
        return static_cast<int64_t>(rng);
    };

    int64_t total_wire = 0;
    int64_t ck = 0;

    for (int64_t batch = 0; batch < 400; batch++) {
        buf.clear();
        for (int64_t i = 0; i < 500; i++) {
            int64_t order_id = (batch * 500 + i + 1) * 131 + (next_rng() & 1023);
            int64_t price_delta = (next_rng() % 200001) - 100000;
            std::string_view sym = symbols[next_rng() & 7];
            int qcnt = static_cast<int>(4 + (next_rng() & 3));
            for (int qi = 0; qi < qcnt; qi++) {
                qs[qi] = 1 + (next_rng() % 5000);
            }
            int64_t reg_id = 1 + (next_rng() & 31);
            int64_t lat_us = (next_rng() % 10001) - 5000;
            std::string_view tag = tags[next_rng() & 7];

            int sym_len = static_cast<int>(sym.size());
            int tag_len = static_cast<int>(tag.size());

            meta.clear();
            put_uvarint(meta, (1 << 3) | 0);
            put_uvarint(meta, reg_id);
            put_uvarint(meta, (2 << 3) | 0);
            put_uvarint(meta, zigzag_enc(lat_us));
            put_uvarint(meta, (3 << 3) | 2);
            put_uvarint(meta, tag_len);
            push_str_bytes(meta, tag);

            packed.clear();
            for (int qi = 0; qi < qcnt; qi++) put_uvarint(packed, qs[qi]);

            msg.clear();
            put_uvarint(msg, (1 << 3) | 0);
            put_uvarint(msg, order_id);
            put_uvarint(msg, (2 << 3) | 0);
            put_uvarint(msg, zigzag_enc(price_delta));
            put_uvarint(msg, (3 << 3) | 2);
            put_uvarint(msg, sym_len);
            push_str_bytes(msg, sym);
            put_uvarint(msg, (4 << 3) | 2);
            put_uvarint(msg, static_cast<int64_t>(packed.size()));
            msg.insert(msg.end(), packed.begin(), packed.end());
            put_uvarint(msg, (5 << 3) | 2);
            put_uvarint(msg, static_cast<int64_t>(meta.size()));
            msg.insert(msg.end(), meta.begin(), meta.end());

            put_uvarint(buf, static_cast<int64_t>(msg.size()));
            buf.insert(buf.end(), msg.begin(), msg.end());
        }

        total_wire += static_cast<int64_t>(buf.size());
        const int64_t* bd = buf.data();
        int pos = 0;
        int blen = static_cast<int>(buf.size());
        while (pos < blen) {
            int64_t mlen = read_uvarint(bd, pos);
            int end = pos + static_cast<int>(mlen);
            int64_t oid = 0, pdelta = 0, sym_sum = 0, q_sum = 0, reg = 0, lat = 0, tlen = 0;
            while (pos < end) {
                int64_t tag_w = read_uvarint(bd, pos);
                int64_t fnum = tag_w >> 3;
                int64_t wtype = tag_w & 7;
                if (wtype == 0) {
                    int64_t val = read_uvarint(bd, pos);
                    if (fnum == 1) oid = val;
                    else if (fnum == 2) pdelta = zigzag_dec(val);
                } else if (wtype == 2) {
                    int64_t ln = read_uvarint(bd, pos);
                    int sub_end = pos + static_cast<int>(ln);
                    if (fnum == 3) {
                        while (pos < sub_end) sym_sum += bd[pos++];
                    } else if (fnum == 4) {
                        while (pos < sub_end) {
                            q_sum += read_uvarint(bd, pos);
                        }
                    } else if (fnum == 5) {
                        while (pos < sub_end) {
                            int64_t mtag = read_uvarint(bd, pos);
                            int64_t mf = mtag >> 3;
                            int64_t mw = mtag & 7;
                            if (mw == 0) {
                                int64_t mv = read_uvarint(bd, pos);
                                if (mf == 1) reg = mv;
                                else if (mf == 2) lat = zigzag_dec(mv);
                            } else if (mw == 2) {
                                int64_t sln = read_uvarint(bd, pos);
                                if (mf == 3) tlen = sln;
                                pos += static_cast<int>(sln);
                            }
                        }
                    } else {
                        pos = sub_end;
                    }
                }
            }
            int64_t row = (oid + pdelta + sym_sum + q_sum + reg * 13 + lat + tlen * 7) % MOD_V;
            if (row < 0) row += MOD_V;
            ck = (ck * 31 + row) % MOD_V;
        }
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(total_wire), static_cast<long long>(ck));
    return 0;
}
