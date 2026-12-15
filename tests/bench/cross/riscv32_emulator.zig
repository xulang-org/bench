const std = @import("std");

inline fn toU32(v: i64) i64 {
    return v & 4294967295;
}

inline fn toS32(v: i64) i64 {
    const x = v & 4294967295;
    return if (x >= 2147483648) (x - 4294967296) else x;
}

inline fn sext(v: i64, bits: u6) i64 {
    const sign_bit = @as(i64, 1) << (bits - 1);
    const mask = (@as(i64, 1) << bits) - 1;
    const x = v & mask;
    return if ((x & sign_bit) != 0) (x - (@as(i64, 1) << bits)) else x;
}

fn emit32(ram: []i64, pc: *usize, insn: i64) void {
    const addr = pc.*;
    const w = toU32(insn);
    ram[addr] = w & 255;
    ram[addr + 1] = (w >> 8) & 255;
    ram[addr + 2] = (w >> 16) & 255;
    ram[addr + 3] = (w >> 24) & 255;
    pc.* = addr + 4;
}

inline fn encR(f7: i64, rs2: i64, rs1: i64, f3: i64, rd: i64, op: i64) i64 {
    return ((f7 & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127);
}

inline fn encI(imm: i64, rs1: i64, f3: i64, rd: i64, op: i64) i64 {
    return ((imm & 4095) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127);
}

inline fn encS(imm: i64, rs2: i64, rs1: i64, f3: i64, op: i64) i64 {
    const im = imm & 4095;
    return (((im >> 5) & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((im & 31) << 7) | (op & 127);
}

inline fn encB(off: i64, rs2: i64, rs1: i64, f3: i64) i64 {
    const im = off & 8191;
    return (((im >> 12) & 1) << 31) | (((im >> 5) & 63) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((im >> 1) & 15) << 8) | (((im >> 11) & 1) << 7) | 99;
}

inline fn encU(imm20: i64, rd: i64, op: i64) i64 {
    return ((imm20 & 1048575) << 12) | ((rd & 31) << 7) | (op & 127);
}

inline fn encJ(off: i64, rd: i64) i64 {
    const im = off & 2097151;
    return (((im >> 20) & 1) << 31) | (((im >> 1) & 1023) << 21) | (((im >> 11) & 1) << 20) | (((im >> 12) & 255) << 12) | ((rd & 31) << 7) | 111;
}

pub fn main(init: std.process.Init) !void {
    const alloc = init.gpa;
    const ram = try alloc.alloc(i64, 65536);
    defer alloc.free(ram);
    @memset(ram, 0);

    var pc_w: usize = 0;
    emit32(ram, &pc_w, encI(0, 0, 0, 10, 19));
    emit32(ram, &pc_w, encU(2, 11, 55));
    emit32(ram, &pc_w, encI(128, 0, 0, 12, 19));
    emit32(ram, &pc_w, encI(0, 0, 0, 13, 19));
    emit32(ram, &pc_w, encI(90, 0, 0, 14, 19));
    emit32(ram, &pc_w, encU(74565, 15, 55));
    emit32(ram, &pc_w, encI(1656, 15, 0, 15, 19));
    emit32(ram, &pc_w, encU(406, 28, 55));
    emit32(ram, &pc_w, encI(1549, 28, 0, 28, 19));
    emit32(ram, &pc_w, encI(1013, 0, 0, 29, 19));

    const round_loop_pc = pc_w;
    emit32(ram, &pc_w, encI(0, 0, 0, 16, 19));
    const fill_loop_pc = pc_w;
    emit32(ram, &pc_w, encI(13, 15, 1, 5, 19));
    emit32(ram, &pc_w, encR(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, encI(17, 15, 5, 5, 19));
    emit32(ram, &pc_w, encR(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, encI(5, 15, 1, 5, 19));
    emit32(ram, &pc_w, encR(0, 5, 15, 4, 15, 51));
    emit32(ram, &pc_w, encR(0, 29, 15, 0, 15, 51));
    emit32(ram, &pc_w, encI(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, encR(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, encS(0, 15, 6, 2, 35));
    emit32(ram, &pc_w, encI(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, encB(@as(i64, @intCast(fill_loop_pc)) - @as(i64, @intCast(pc_w)), 12, 16, 4));

    emit32(ram, &pc_w, encI(1, 0, 0, 16, 19));
    const sort_outer_pc = pc_w;
    const sort_outer_bge_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, encI(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, encR(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, encI(0, 6, 2, 7, 3));
    emit32(ram, &pc_w, encI(-1, 16, 0, 17, 19));
    const sort_inner_pc = pc_w;
    const sort_inner_blt_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, encI(2, 17, 1, 8, 19));
    emit32(ram, &pc_w, encR(0, 8, 11, 0, 8, 51));
    emit32(ram, &pc_w, encI(0, 8, 2, 9, 3));
    const sort_inner_cmp_pc = pc_w;
    emit32(ram, &pc_w, 0);
    emit32(ram, &pc_w, encS(4, 9, 8, 2, 35));
    emit32(ram, &pc_w, encI(-1, 17, 0, 17, 19));
    emit32(ram, &pc_w, encJ(@as(i64, @intCast(sort_inner_pc)) - @as(i64, @intCast(pc_w)), 0));
    const inner_done_pc = pc_w;
    emit32(ram, &pc_w, encI(2, 17, 1, 8, 19));
    emit32(ram, &pc_w, encR(0, 8, 11, 0, 8, 51));
    emit32(ram, &pc_w, encS(4, 7, 8, 2, 35));
    emit32(ram, &pc_w, encI(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, encJ(@as(i64, @intCast(sort_outer_pc)) - @as(i64, @intCast(pc_w)), 0));

    const sort_done_pc = pc_w;
    var tmp_pc = sort_outer_bge_pc;
    emit32(ram, &tmp_pc, encB(@as(i64, @intCast(sort_done_pc)) - @as(i64, @intCast(sort_outer_bge_pc)), 12, 16, 5));
    tmp_pc = sort_inner_blt_pc;
    emit32(ram, &tmp_pc, encB(@as(i64, @intCast(inner_done_pc)) - @as(i64, @intCast(sort_inner_blt_pc)), 0, 17, 4));
    tmp_pc = sort_inner_cmp_pc;
    emit32(ram, &tmp_pc, encB(@as(i64, @intCast(inner_done_pc)) - @as(i64, @intCast(sort_inner_cmp_pc)), 9, 7, 5));

    emit32(ram, &pc_w, encI(0, 0, 0, 16, 19));
    const hash_loop_pc = pc_w;
    emit32(ram, &pc_w, encI(2, 16, 1, 6, 19));
    emit32(ram, &pc_w, encR(0, 6, 11, 0, 6, 51));
    emit32(ram, &pc_w, encI(0, 6, 2, 5, 3));
    emit32(ram, &pc_w, encI(1, 6, 4, 7, 3));
    emit32(ram, &pc_w, encI(2, 6, 1, 8, 3));
    emit32(ram, &pc_w, encR(0, 7, 5, 4, 5, 51));
    emit32(ram, &pc_w, encR(0, 8, 5, 0, 5, 51));
    emit32(ram, &pc_w, encI(5, 10, 1, 9, 19));
    emit32(ram, &pc_w, encR(0, 10, 9, 0, 10, 51));
    emit32(ram, &pc_w, encR(0, 5, 10, 4, 10, 51));
    emit32(ram, &pc_w, encI(1, 16, 0, 16, 19));
    emit32(ram, &pc_w, encB(@as(i64, @intCast(hash_loop_pc)) - @as(i64, @intCast(pc_w)), 12, 16, 4));

    emit32(ram, &pc_w, encI(1, 13, 0, 13, 19));
    emit32(ram, &pc_w, encB(@as(i64, @intCast(round_loop_pc)) - @as(i64, @intCast(pc_w)), 14, 13, 4));
    emit32(ram, &pc_w, 1048691);

    var reg: [32]i64 = @splat(0);
    var pc: i64 = 0;
    var inst_count: i64 = 0;
    while (true) {
        const pc_u: usize = @intCast(pc);
        const insn = ram[pc_u] | (ram[pc_u + 1] << 8) | (ram[pc_u + 2] << 16) | (ram[pc_u + 3] << 24);
        inst_count += 1;
        const op = insn & 127;
        const rd: usize = @intCast((insn >> 7) & 31);
        const f3 = (insn >> 12) & 7;
        const rs1: usize = @intCast((insn >> 15) & 31);
        const rs2: usize = @intCast((insn >> 20) & 31);
        const f7 = (insn >> 25) & 127;
        var next_pc = pc + 4;

        if (op == 55) {
            if (rd != 0) reg[rd] = toU32(insn & 4294963200);
        } else if (op == 23) {
            if (rd != 0) reg[rd] = toU32(pc + (insn & 4294963200));
        } else if (op == 111) {
            const imm_j = (((insn >> 31) & 1) << 20) | (((insn >> 12) & 255) << 12) | (((insn >> 20) & 1) << 11) | (((insn >> 21) & 1023) << 1);
            const off = sext(imm_j, 21);
            if (rd != 0) reg[rd] = toU32(next_pc);
            next_pc = toU32(pc + off);
        } else if (op == 103) {
            const imm = sext(insn >> 20, 12);
            const t = toU32(reg[rs1] + imm) & 4294967294;
            if (rd != 0) reg[rd] = toU32(next_pc);
            next_pc = t;
        } else if (op == 99) {
            const imm_b = (((insn >> 31) & 1) << 12) | (((insn >> 7) & 1) << 11) | (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1);
            const off = sext(imm_b, 13);
            const v1 = reg[rs1];
            const v2 = reg[rs2];
            var taken = false;
            if (f3 == 0) {
                taken = (v1 == v2);
            } else if (f3 == 1) {
                taken = (v1 != v2);
            } else if (f3 == 4) {
                taken = (toS32(v1) < toS32(v2));
            } else if (f3 == 5) {
                taken = (toS32(v1) >= toS32(v2));
            } else if (f3 == 6) {
                taken = (v1 < v2);
            } else if (f3 == 7) {
                taken = (v1 >= v2);
            }
            if (taken) next_pc = toU32(pc + off);
        } else if (op == 3) {
            const imm = sext(insn >> 20, 12);
            const addr: usize = @intCast((reg[rs1] + imm) & 65535);
            var val: i64 = 0;
            if (f3 == 0) {
                val = toU32(sext(ram[addr], 8));
            } else if (f3 == 1) {
                val = toU32(sext(ram[addr] | (ram[addr + 1] << 8), 16));
            } else if (f3 == 2) {
                val = ram[addr] | (ram[addr + 1] << 8) | (ram[addr + 2] << 16) | (ram[addr + 3] << 24);
            } else if (f3 == 4) {
                val = ram[addr];
            } else if (f3 == 5) {
                val = ram[addr] | (ram[addr + 1] << 8);
            }
            if (rd != 0) reg[rd] = val;
        } else if (op == 35) {
            const imm_s = (((insn >> 25) & 127) << 5) | ((insn >> 7) & 31);
            const imm = sext(imm_s, 12);
            const addr: usize = @intCast((reg[rs1] + imm) & 65535);
            const v = reg[rs2];
            if (f3 == 0) {
                ram[addr] = v & 255;
            } else if (f3 == 1) {
                ram[addr] = v & 255;
                ram[addr + 1] = (v >> 8) & 255;
            } else if (f3 == 2) {
                ram[addr] = v & 255;
                ram[addr + 1] = (v >> 8) & 255;
                ram[addr + 2] = (v >> 16) & 255;
                ram[addr + 3] = (v >> 24) & 255;
            }
        } else if (op == 19) {
            const imm = sext(insn >> 20, 12);
            const v1 = reg[rs1];
            const sh: u6 = @intCast((insn >> 20) & 31);
            var res: i64 = 0;
            if (f3 == 0) {
                res = toU32(v1 + imm);
            } else if (f3 == 2) {
                if (toS32(v1) < imm) res = 1;
            } else if (f3 == 3) {
                if (v1 < toU32(imm)) res = 1;
            } else if (f3 == 4) {
                res = toU32(v1 ^ imm);
            } else if (f3 == 6) {
                res = toU32(v1 | imm);
            } else if (f3 == 7) {
                res = toU32(v1 & imm);
            } else if (f3 == 1) {
                res = toU32(v1 << sh);
            } else if (f3 == 5) {
                res = if ((f7 & 32) != 0) toU32(toS32(v1) >> sh) else (v1 >> sh);
            }
            if (rd != 0) reg[rd] = res;
        } else if (op == 51) {
            const v1 = reg[rs1];
            const v2 = reg[rs2];
            const sh: u6 = @intCast(v2 & 31);
            var res: i64 = 0;
            if (f3 == 0) {
                res = if ((f7 & 32) != 0) toU32(v1 - v2) else toU32(v1 + v2);
            } else if (f3 == 1) {
                res = toU32(v1 << sh);
            } else if (f3 == 2) {
                if (toS32(v1) < toS32(v2)) res = 1;
            } else if (f3 == 3) {
                if (v1 < v2) res = 1;
            } else if (f3 == 4) {
                res = toU32(v1 ^ v2);
            } else if (f3 == 5) {
                res = if ((f7 & 32) != 0) toU32(toS32(v1) >> sh) else (v1 >> sh);
            } else if (f3 == 6) {
                res = toU32(v1 | v2);
            } else if (f3 == 7) {
                res = toU32(v1 & v2);
            }
            if (rd != 0) reg[rd] = res;
        } else if (op == 115) {
            break;
        }
        reg[0] = 0;
        pc = next_pc;
    }

    var out_buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &out_buf);
    try writer.interface.print("{d}\n{d}\n", .{ inst_count, reg[10] });
    try writer.interface.flush();
}
