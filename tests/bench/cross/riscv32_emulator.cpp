#include <array>
#include <cstdint>
#include <cstdio>
#include <vector>

namespace {

int64_t to_u32(int64_t v) {
    return static_cast<int64_t>(static_cast<uint64_t>(v) & 4294967295ULL);
}

int64_t to_s32(int64_t v) {
    int64_t x = to_u32(v);
    return (x >= 2147483648LL) ? (x - 4294967296LL) : x;
}

int64_t sext(int64_t v, int bits) {
    uint64_t sign_bit = 1ULL << (bits - 1);
    uint64_t mask = (1ULL << bits) - 1ULL;
    uint64_t x = static_cast<uint64_t>(v) & mask;
    return (x & sign_bit) ? static_cast<int64_t>(x) - static_cast<int64_t>(1ULL << bits)
                          : static_cast<int64_t>(x);
}

void emit32(std::vector<int64_t>& ram, int& pc, int64_t insn) {
    size_t addr = static_cast<size_t>(pc);
    uint64_t w = static_cast<uint64_t>(to_u32(insn));
    ram[addr] = static_cast<int64_t>(w & 255ULL);
    ram[addr + 1] = static_cast<int64_t>((w >> 8) & 255ULL);
    ram[addr + 2] = static_cast<int64_t>((w >> 16) & 255ULL);
    ram[addr + 3] = static_cast<int64_t>((w >> 24) & 255ULL);
    pc += 4;
}

int64_t enc_r(int64_t f7, int64_t rs2, int64_t rs1, int64_t f3, int64_t rd, int64_t op) {
    uint64_t u = ((static_cast<uint64_t>(f7) & 127ULL) << 25) |
                 ((static_cast<uint64_t>(rs2) & 31ULL) << 20) |
                 ((static_cast<uint64_t>(rs1) & 31ULL) << 15) |
                 ((static_cast<uint64_t>(f3) & 7ULL) << 12) |
                 ((static_cast<uint64_t>(rd) & 31ULL) << 7) |
                 (static_cast<uint64_t>(op) & 127ULL);
    return static_cast<int64_t>(u);
}

int64_t enc_i(int64_t imm, int64_t rs1, int64_t f3, int64_t rd, int64_t op) {
    uint64_t u = ((static_cast<uint64_t>(imm) & 4095ULL) << 20) |
                 ((static_cast<uint64_t>(rs1) & 31ULL) << 15) |
                 ((static_cast<uint64_t>(f3) & 7ULL) << 12) |
                 ((static_cast<uint64_t>(rd) & 31ULL) << 7) |
                 (static_cast<uint64_t>(op) & 127ULL);
    return static_cast<int64_t>(u);
}

int64_t enc_s(int64_t imm, int64_t rs2, int64_t rs1, int64_t f3, int64_t op) {
    uint64_t im = static_cast<uint64_t>(imm) & 4095ULL;
    uint64_t u = (((im >> 5) & 127ULL) << 25) |
                 ((static_cast<uint64_t>(rs2) & 31ULL) << 20) |
                 ((static_cast<uint64_t>(rs1) & 31ULL) << 15) |
                 ((static_cast<uint64_t>(f3) & 7ULL) << 12) |
                 ((im & 31ULL) << 7) |
                 (static_cast<uint64_t>(op) & 127ULL);
    return static_cast<int64_t>(u);
}

int64_t enc_b(int64_t off, int64_t rs2, int64_t rs1, int64_t f3) {
    uint64_t im = static_cast<uint64_t>(off) & 8191ULL;
    uint64_t u = (((im >> 12) & 1ULL) << 31) |
                 (((im >> 5) & 63ULL) << 25) |
                 ((static_cast<uint64_t>(rs2) & 31ULL) << 20) |
                 ((static_cast<uint64_t>(rs1) & 31ULL) << 15) |
                 ((static_cast<uint64_t>(f3) & 7ULL) << 12) |
                 (((im >> 1) & 15ULL) << 8) |
                 (((im >> 11) & 1ULL) << 7) |
                 99ULL;
    return static_cast<int64_t>(u);
}

int64_t enc_u(int64_t imm20, int64_t rd, int64_t op) {
    uint64_t u = ((static_cast<uint64_t>(imm20) & 1048575ULL) << 12) |
                 ((static_cast<uint64_t>(rd) & 31ULL) << 7) |
                 (static_cast<uint64_t>(op) & 127ULL);
    return static_cast<int64_t>(u);
}

int64_t enc_j(int64_t off, int64_t rd) {
    uint64_t im = static_cast<uint64_t>(off) & 2097151ULL;
    uint64_t u = (((im >> 20) & 1ULL) << 31) |
                 (((im >> 1) & 1023ULL) << 21) |
                 (((im >> 11) & 1ULL) << 20) |
                 (((im >> 12) & 255ULL) << 12) |
                 ((static_cast<uint64_t>(rd) & 31ULL) << 7) |
                 111ULL;
    return static_cast<int64_t>(u);
}

}  // namespace

int main() {
    std::vector<int64_t> ram(65536, 0);
    int pc_w = 0;
    emit32(ram, pc_w, enc_i(0, 0, 0, 10, 19));
    emit32(ram, pc_w, enc_u(2, 11, 55));
    emit32(ram, pc_w, enc_i(128, 0, 0, 12, 19));
    emit32(ram, pc_w, enc_i(0, 0, 0, 13, 19));
    emit32(ram, pc_w, enc_i(90, 0, 0, 14, 19));
    emit32(ram, pc_w, enc_u(74565, 15, 55));
    emit32(ram, pc_w, enc_i(1656, 15, 0, 15, 19));
    emit32(ram, pc_w, enc_u(406, 28, 55));
    emit32(ram, pc_w, enc_i(1549, 28, 0, 28, 19));
    emit32(ram, pc_w, enc_i(1013, 0, 0, 29, 19));

    int round_loop_pc = pc_w;
    emit32(ram, pc_w, enc_i(0, 0, 0, 16, 19));
    int fill_loop_pc = pc_w;
    emit32(ram, pc_w, enc_i(13, 15, 1, 5, 19));
    emit32(ram, pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, pc_w, enc_i(17, 15, 5, 5, 19));
    emit32(ram, pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, pc_w, enc_i(5, 15, 1, 5, 19));
    emit32(ram, pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, pc_w, enc_r(0, 29, 15, 0, 15, 51));
    emit32(ram, pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, pc_w, enc_s(0, 15, 6, 2, 35));
    emit32(ram, pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, pc_w, enc_b(fill_loop_pc - pc_w, 12, 16, 4));

    emit32(ram, pc_w, enc_i(1, 0, 0, 16, 19));
    int sort_outer_pc = pc_w;
    int sort_outer_bge_pc = pc_w;
    emit32(ram, pc_w, 0);
    emit32(ram, pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, pc_w, enc_i(0, 6, 2, 7, 3));
    emit32(ram, pc_w, enc_i(-1, 16, 0, 17, 19));
    int sort_inner_pc = pc_w;
    int sort_inner_blt_pc = pc_w;
    emit32(ram, pc_w, 0);
    emit32(ram, pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(ram, pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(ram, pc_w, enc_i(0, 8, 2, 9, 3));
    int sort_inner_cmp_pc = pc_w;
    emit32(ram, pc_w, 0);
    emit32(ram, pc_w, enc_s(4, 9, 8, 2, 35));
    emit32(ram, pc_w, enc_i(-1, 17, 0, 17, 19));
    emit32(ram, pc_w, enc_j(sort_inner_pc - pc_w, 0));
    int inner_done_pc = pc_w;
    emit32(ram, pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(ram, pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(ram, pc_w, enc_s(4, 7, 8, 2, 35));
    emit32(ram, pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, pc_w, enc_j(sort_outer_pc - pc_w, 0));

    int sort_done_pc = pc_w;
    int tmp_pc = sort_outer_bge_pc;
    emit32(ram, tmp_pc, enc_b(sort_done_pc - sort_outer_bge_pc, 12, 16, 5));
    tmp_pc = sort_inner_blt_pc;
    emit32(ram, tmp_pc, enc_b(inner_done_pc - sort_inner_blt_pc, 0, 17, 4));
    tmp_pc = sort_inner_cmp_pc;
    emit32(ram, tmp_pc, enc_b(inner_done_pc - sort_inner_cmp_pc, 9, 7, 5));

    emit32(ram, pc_w, enc_i(0, 0, 0, 16, 19));
    int hash_loop_pc = pc_w;
    emit32(ram, pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, pc_w, enc_i(0, 6, 2, 5, 3));
    emit32(ram, pc_w, enc_i(1, 6, 4, 7, 3));
    emit32(ram, pc_w, enc_i(2, 6, 1, 8, 3));
    emit32(ram, pc_w, enc_r(0, 7, 5, 4, 5, 51));
    emit32(ram, pc_w, enc_r(0, 8, 5, 0, 5, 51));
    emit32(ram, pc_w, enc_i(5, 10, 1, 9, 19));
    emit32(ram, pc_w, enc_r(0, 10, 9, 0, 10, 51));
    emit32(ram, pc_w, enc_r(0, 5, 10, 4, 10, 51));
    emit32(ram, pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, pc_w, enc_b(hash_loop_pc - pc_w, 12, 16, 4));

    emit32(ram, pc_w, enc_i(1, 13, 0, 13, 19));
    emit32(ram, pc_w, enc_b(round_loop_pc - pc_w, 14, 13, 4));
    emit32(ram, pc_w, 1048691);

    std::array<int64_t, 32> reg{};
    int64_t pc = 0;
    int64_t inst_count = 0;
    for (;;) {
        size_t ipc = static_cast<size_t>(pc);
        uint64_t uinsn = static_cast<uint64_t>(ram[ipc]) |
                         (static_cast<uint64_t>(ram[ipc + 1]) << 8) |
                         (static_cast<uint64_t>(ram[ipc + 2]) << 16) |
                         (static_cast<uint64_t>(ram[ipc + 3]) << 24);
        int64_t insn = static_cast<int64_t>(uinsn);
        ++inst_count;

        int64_t op = static_cast<int64_t>(uinsn & 127ULL);
        size_t rd = static_cast<size_t>((uinsn >> 7) & 31ULL);
        int64_t f3 = static_cast<int64_t>((uinsn >> 12) & 7ULL);
        size_t rs1 = static_cast<size_t>((uinsn >> 15) & 31ULL);
        size_t rs2 = static_cast<size_t>((uinsn >> 20) & 31ULL);
        int64_t f7 = static_cast<int64_t>((uinsn >> 25) & 127ULL);
        int64_t next_pc = pc + 4;

        if (op == 55) {
            if (rd != 0) reg[rd] = to_u32(static_cast<int64_t>(uinsn & 4294963200ULL));
        } else if (op == 23) {
            if (rd != 0) reg[rd] = to_u32(pc + static_cast<int64_t>(uinsn & 4294963200ULL));
        } else if (op == 111) {
            uint64_t imm_j = (((uinsn >> 31) & 1ULL) << 20) |
                             (((uinsn >> 12) & 255ULL) << 12) |
                             (((uinsn >> 20) & 1ULL) << 11) |
                             (((uinsn >> 21) & 1023ULL) << 1);
            int64_t off = sext(static_cast<int64_t>(imm_j), 21);
            if (rd != 0) reg[rd] = to_u32(next_pc);
            next_pc = to_u32(pc + off);
        } else if (op == 103) {
            int64_t imm = sext(static_cast<int64_t>(uinsn >> 20), 12);
            int64_t t = to_u32(reg[rs1] + imm) & 4294967294LL;
            if (rd != 0) reg[rd] = to_u32(next_pc);
            next_pc = t;
        } else if (op == 99) {
            uint64_t imm_b = (((uinsn >> 31) & 1ULL) << 12) |
                             (((uinsn >> 7) & 1ULL) << 11) |
                             (((uinsn >> 25) & 63ULL) << 5) |
                             (((uinsn >> 8) & 15ULL) << 1);
            int64_t off = sext(static_cast<int64_t>(imm_b), 13);
            int64_t v1 = reg[rs1];
            int64_t v2 = reg[rs2];
            bool taken = false;
            if (f3 == 0) taken = (v1 == v2);
            else if (f3 == 1) taken = (v1 != v2);
            else if (f3 == 4) taken = (to_s32(v1) < to_s32(v2));
            else if (f3 == 5) taken = (to_s32(v1) >= to_s32(v2));
            else if (f3 == 6) taken = (v1 < v2);
            else if (f3 == 7) taken = (v1 >= v2);
            if (taken) next_pc = to_u32(pc + off);
        } else if (op == 3) {
            int64_t imm = sext(static_cast<int64_t>(uinsn >> 20), 12);
            size_t addr = static_cast<size_t>((reg[rs1] + imm) & 65535LL);
            int64_t val = 0;
            if (f3 == 0) val = to_u32(sext(ram[addr], 8));
            else if (f3 == 1) val = to_u32(sext(ram[addr] | (ram[addr + 1] << 8), 16));
            else if (f3 == 2) {
                val = static_cast<int64_t>(static_cast<uint64_t>(ram[addr]) |
                                           (static_cast<uint64_t>(ram[addr + 1]) << 8) |
                                           (static_cast<uint64_t>(ram[addr + 2]) << 16) |
                                           (static_cast<uint64_t>(ram[addr + 3]) << 24));
            } else if (f3 == 4) val = ram[addr];
            else if (f3 == 5) val = ram[addr] | (ram[addr + 1] << 8);
            if (rd != 0) reg[rd] = val;
        } else if (op == 35) {
            uint64_t imm_s = (((uinsn >> 25) & 127ULL) << 5) | ((uinsn >> 7) & 31ULL);
            int64_t imm = sext(static_cast<int64_t>(imm_s), 12);
            size_t addr = static_cast<size_t>((reg[rs1] + imm) & 65535LL);
            uint64_t v = static_cast<uint64_t>(reg[rs2]);
            if (f3 == 0) {
                ram[addr] = static_cast<int64_t>(v & 255ULL);
            } else if (f3 == 1) {
                ram[addr] = static_cast<int64_t>(v & 255ULL);
                ram[addr + 1] = static_cast<int64_t>((v >> 8) & 255ULL);
            } else if (f3 == 2) {
                ram[addr] = static_cast<int64_t>(v & 255ULL);
                ram[addr + 1] = static_cast<int64_t>((v >> 8) & 255ULL);
                ram[addr + 2] = static_cast<int64_t>((v >> 16) & 255ULL);
                ram[addr + 3] = static_cast<int64_t>((v >> 24) & 255ULL);
            }
        } else if (op == 19) {
            int64_t imm = sext(static_cast<int64_t>(uinsn >> 20), 12);
            int64_t v1 = reg[rs1];
            int sh = static_cast<int>((uinsn >> 20) & 31ULL);
            int64_t res = 0;
            if (f3 == 0) res = to_u32(v1 + imm);
            else if (f3 == 2) { if (to_s32(v1) < imm) res = 1; }
            else if (f3 == 3) { if (v1 < to_u32(imm)) res = 1; }
            else if (f3 == 4) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) ^ static_cast<uint64_t>(imm)));
            else if (f3 == 6) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) | static_cast<uint64_t>(imm)));
            else if (f3 == 7) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) & static_cast<uint64_t>(imm)));
            else if (f3 == 1) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) << sh));
            else if (f3 == 5) {
                res = (f7 & 32) ? to_u32(to_s32(v1) >> sh)
                                : static_cast<int64_t>(static_cast<uint64_t>(v1) >> sh);
            }
            if (rd != 0) reg[rd] = res;
        } else if (op == 51) {
            int64_t v1 = reg[rs1];
            int64_t v2 = reg[rs2];
            int sh = static_cast<int>(static_cast<uint64_t>(v2) & 31ULL);
            int64_t res = 0;
            if (f3 == 0) res = (f7 & 32) ? to_u32(v1 - v2) : to_u32(v1 + v2);
            else if (f3 == 1) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) << sh));
            else if (f3 == 2) { if (to_s32(v1) < to_s32(v2)) res = 1; }
            else if (f3 == 3) { if (v1 < v2) res = 1; }
            else if (f3 == 4) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) ^ static_cast<uint64_t>(v2)));
            else if (f3 == 5) {
                res = (f7 & 32) ? to_u32(to_s32(v1) >> sh)
                                : static_cast<int64_t>(static_cast<uint64_t>(v1) >> sh);
            }
            else if (f3 == 6) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) | static_cast<uint64_t>(v2)));
            else if (f3 == 7) res = to_u32(static_cast<int64_t>(static_cast<uint64_t>(v1) & static_cast<uint64_t>(v2)));
            if (rd != 0) reg[rd] = res;
        } else if (op == 115) {
            (void)insn;
            break;
        }
        reg[0] = 0;
        pc = next_pc;
    }

    std::printf("%lld\n%lld\n", static_cast<long long>(inst_count), static_cast<long long>(reg[10]));
    return 0;
}
