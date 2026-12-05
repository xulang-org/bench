#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int64_t to_u32(int64_t v) { return v & 4294967295LL; }
static int64_t to_s32(int64_t v) {
    int64_t x = v & 4294967295LL;
    return (x >= 2147483648LL) ? (x - 4294967296LL) : x;
}
static int64_t sext(int64_t v, int bits) {
    int64_t sign_bit = 1LL << (bits - 1);
    int64_t mask = (1LL << bits) - 1;
    int64_t x = v & mask;
    return (x & sign_bit) ? (x - (1LL << bits)) : x;
}
static void emit32(int64_t *ram, int *pc, int64_t insn) {
    int addr = *pc;
    int64_t w = to_u32(insn);
    ram[addr] = w & 255;
    ram[addr + 1] = (w >> 8) & 255;
    ram[addr + 2] = (w >> 16) & 255;
    ram[addr + 3] = (w >> 24) & 255;
    *pc = addr + 4;
}
static int64_t enc_r(int64_t f7, int64_t rs2, int64_t rs1, int64_t f3, int64_t rd, int64_t op) {
    return ((f7 & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127);
}
static int64_t enc_i(int64_t imm, int64_t rs1, int64_t f3, int64_t rd, int64_t op) {
    return ((imm & 4095) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127);
}
static int64_t enc_s(int64_t imm, int64_t rs2, int64_t rs1, int64_t f3, int64_t op) {
    int64_t im = imm & 4095;
    return (((im >> 5) & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((im & 31) << 7) | (op & 127);
}
static int64_t enc_b(int64_t off, int64_t rs2, int64_t rs1, int64_t f3) {
    int64_t im = off & 8191;
    return (((im >> 12) & 1) << 31) | (((im >> 5) & 63) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((im >> 1) & 15) << 8) | (((im >> 11) & 1) << 7) | 99;
}
static int64_t enc_u(int64_t imm20, int64_t rd, int64_t op) {
    return ((imm20 & 1048575) << 12) | ((rd & 31) << 7) | (op & 127);
}
static int64_t enc_j(int64_t off, int64_t rd) {
    int64_t im = off & 2097151;
    return (((im >> 20) & 1) << 31) | (((im >> 1) & 1023) << 21) | (((im >> 11) & 1) << 20) | (((im >> 12) & 255) << 12) | ((rd & 31) << 7) | 111;
}

int main(void) {
    int64_t *ram = (int64_t *)calloc(65536, sizeof(int64_t));
    int pc_w = 0;
    emit32(ram, &pc_w, enc_i(0, 0, 0, 10, 19));
    emit32(ram, &pc_w, enc_u(2, 11, 55));
    emit32(ram, &pc_w, enc_i(128, 0, 0, 12, 19));
    emit32(ram, &pc_w, enc_i(0, 0, 0, 13, 19));
    emit32(ram, &pc_w, enc_i(90, 0, 0, 14, 19));
    emit32(ram, &pc_w, enc_u(74565, 15, 55));
    emit32(ram, &pc_w, enc_i(1656, 15, 0, 15, 19));
    emit32(ram, &pc_w, enc_u(406, 28, 55));
    emit32(ram, &pc_w, enc_i(1549, 28, 0, 28, 19));
    emit32(ram, &pc_w, enc_i(1013, 0, 0, 29, 19));

    int round_loop_pc = pc_w;
    emit32(ram, &pc_w, enc_i(0, 0, 0, 16, 19));
    int fill_loop_pc = pc_w;
    emit32(ram, &pc_w, enc_i(13, 15, 1, 5, 19));
    emit32(ram, &pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, enc_i(17, 15, 5, 5, 19));
    emit32(ram, &pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, enc_i(5, 15, 1, 5, 19));
    emit32(ram, &pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, enc_r(0, 29, 15, 0, 15, 51));
    emit32(ram, &pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, enc_s(0, 15, 6, 2, 35));
    emit32(ram, &pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, enc_b(fill_loop_pc - pc_w, 12, 16, 4));

    emit32(ram, &pc_w, enc_i(1, 0, 0, 16, 19));
    int sort_outer_pc = pc_w, sort_outer_bge_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, enc_i(0, 6, 2, 7, 3));
    emit32(ram, &pc_w, enc_i(-1, 16, 0, 17, 19));
    int sort_inner_pc = pc_w, sort_inner_blt_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(ram, &pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(ram, &pc_w, enc_i(0, 8, 2, 9, 3));
    int sort_inner_cmp_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, enc_s(4, 9, 8, 2, 35));
    emit32(ram, &pc_w, enc_i(-1, 17, 0, 17, 19));
    emit32(ram, &pc_w, enc_j(sort_inner_pc - pc_w, 0));
    int inner_done_pc = pc_w;
    emit32(ram, &pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(ram, &pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(ram, &pc_w, enc_s(4, 7, 8, 2, 35));
    emit32(ram, &pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, enc_j(sort_outer_pc - pc_w, 0));

    int sort_done_pc = pc_w;
    int tmp_pc = sort_outer_bge_pc;
    emit32(ram, &tmp_pc, enc_b(sort_done_pc - sort_outer_bge_pc, 12, 16, 5));
    tmp_pc = sort_inner_blt_pc;
    emit32(ram, &tmp_pc, enc_b(inner_done_pc - sort_inner_blt_pc, 0, 17, 4));
    tmp_pc = sort_inner_cmp_pc;
    emit32(ram, &tmp_pc, enc_b(inner_done_pc - sort_inner_cmp_pc, 9, 7, 5));

    emit32(ram, &pc_w, enc_i(0, 0, 0, 16, 19));
    int hash_loop_pc = pc_w;
    emit32(ram, &pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, enc_i(0, 6, 2, 5, 3));
    emit32(ram, &pc_w, enc_i(1, 6, 4, 7, 3));
    emit32(ram, &pc_w, enc_i(2, 6, 1, 8, 3));
    emit32(ram, &pc_w, enc_r(0, 7, 5, 4, 5, 51));
    emit32(ram, &pc_w, enc_r(0, 8, 5, 0, 5, 51));
    emit32(ram, &pc_w, enc_i(5, 10, 1, 9, 19));
    emit32(ram, &pc_w, enc_r(0, 10, 9, 0, 10, 51));
    emit32(ram, &pc_w, enc_r(0, 5, 10, 4, 10, 51));
    emit32(ram, &pc_w, enc_i(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, enc_b(hash_loop_pc - pc_w, 12, 16, 4));

    emit32(ram, &pc_w, enc_i(1, 13, 0, 13, 19));
    emit32(ram, &pc_w, enc_b(round_loop_pc - pc_w, 14, 13, 4));
    emit32(ram, &pc_w, 1048691);

    int64_t reg[32] = {0};
    int64_t pc = 0, inst_count = 0;
    for (;;) {
        int64_t insn = ram[pc] | (ram[pc + 1] << 8) | (ram[pc + 2] << 16) | (ram[pc + 3] << 24);
        inst_count++;
        int64_t op = insn & 127, rd = (insn >> 7) & 31, f3 = (insn >> 12) & 7;
        int64_t rs1 = (insn >> 15) & 31, rs2 = (insn >> 20) & 31, f7 = (insn >> 25) & 127;
        int64_t next_pc = pc + 4;

        if (op == 55) {
            if (rd != 0) reg[rd] = to_u32(insn & 4294963200LL);
        } else if (op == 23) {
            if (rd != 0) reg[rd] = to_u32(pc + (insn & 4294963200LL));
        } else if (op == 111) {
            int64_t imm_j = (((insn >> 31) & 1) << 20) | (((insn >> 12) & 255) << 12) | (((insn >> 20) & 1) << 11) | (((insn >> 21) & 1023) << 1);
            int64_t off = sext(imm_j, 21);
            if (rd != 0) reg[rd] = to_u32(next_pc);
            next_pc = to_u32(pc + off);
        } else if (op == 103) {
            int64_t imm = sext(insn >> 20, 12);
            int64_t t = to_u32(reg[rs1] + imm) & 4294967294LL;
            if (rd != 0) reg[rd] = to_u32(next_pc);
            next_pc = t;
        } else if (op == 99) {
            int64_t imm_b = (((insn >> 31) & 1) << 12) | (((insn >> 7) & 1) << 11) | (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1);
            int64_t off = sext(imm_b, 13);
            int64_t v1 = reg[rs1], v2 = reg[rs2];
            int taken = 0;
            if (f3 == 0) taken = (v1 == v2);
            else if (f3 == 1) taken = (v1 != v2);
            else if (f3 == 4) taken = (to_s32(v1) < to_s32(v2));
            else if (f3 == 5) taken = (to_s32(v1) >= to_s32(v2));
            else if (f3 == 6) taken = (v1 < v2);
            else if (f3 == 7) taken = (v1 >= v2);
            if (taken) next_pc = to_u32(pc + off);
        } else if (op == 3) {
            int64_t imm = sext(insn >> 20, 12);
            int64_t addr = (reg[rs1] + imm) & 65535;
            int64_t val = 0;
            if (f3 == 0) val = to_u32(sext(ram[addr], 8));
            else if (f3 == 1) val = to_u32(sext(ram[addr] | (ram[addr + 1] << 8), 16));
            else if (f3 == 2) val = ram[addr] | (ram[addr + 1] << 8) | (ram[addr + 2] << 16) | (ram[addr + 3] << 24);
            else if (f3 == 4) val = ram[addr];
            else if (f3 == 5) val = ram[addr] | (ram[addr + 1] << 8);
            if (rd != 0) reg[rd] = val;
        } else if (op == 35) {
            int64_t imm_s = (((insn >> 25) & 127) << 5) | ((insn >> 7) & 31);
            int64_t imm = sext(imm_s, 12);
            int64_t addr = (reg[rs1] + imm) & 65535;
            int64_t v = reg[rs2];
            if (f3 == 0) ram[addr] = v & 255;
            else if (f3 == 1) { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255; }
            else if (f3 == 2) { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255; ram[addr + 2] = (v >> 16) & 255; ram[addr + 3] = (v >> 24) & 255; }
        } else if (op == 19) {
            int64_t imm = sext(insn >> 20, 12);
            int64_t v1 = reg[rs1];
            int sh = (int)((insn >> 20) & 31);
            int64_t res = 0;
            if (f3 == 0) res = to_u32(v1 + imm);
            else if (f3 == 2) { if (to_s32(v1) < imm) res = 1; }
            else if (f3 == 3) { if (v1 < to_u32(imm)) res = 1; }
            else if (f3 == 4) res = to_u32(v1 ^ imm);
            else if (f3 == 6) res = to_u32(v1 | imm);
            else if (f3 == 7) res = to_u32(v1 & imm);
            else if (f3 == 1) res = to_u32(v1 << sh);
            else if (f3 == 5) res = (f7 & 32) ? to_u32(to_s32(v1) >> sh) : (v1 >> sh);
            if (rd != 0) reg[rd] = res;
        } else if (op == 51) {
            int64_t v1 = reg[rs1], v2 = reg[rs2];
            int sh = (int)(v2 & 31);
            int64_t res = 0;
            if (f3 == 0) res = (f7 & 32) ? to_u32(v1 - v2) : to_u32(v1 + v2);
            else if (f3 == 1) res = to_u32(v1 << sh);
            else if (f3 == 2) { if (to_s32(v1) < to_s32(v2)) res = 1; }
            else if (f3 == 3) { if (v1 < v2) res = 1; }
            else if (f3 == 4) res = to_u32(v1 ^ v2);
            else if (f3 == 5) res = (f7 & 32) ? to_u32(to_s32(v1) >> sh) : (v1 >> sh);
            else if (f3 == 6) res = to_u32(v1 | v2);
            else if (f3 == 7) res = to_u32(v1 & v2);
            if (rd != 0) reg[rd] = res;
        } else if (op == 115) {
            break;
        }
        reg[0] = 0;
        pc = next_pc;
    }
    free(ram);
    printf("%" PRId64 "\n%" PRId64 "\n", inst_count, reg[10]);
    return 0;
}
