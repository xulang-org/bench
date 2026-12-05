fn to_u32(v: i64) -> i64 { v & 4294967295 }
fn to_s32(v: i64) -> i64 {
    let x = v & 4294967295;
    if x >= 2147483648 { x - 4294967296 } else { x }
}
fn sext(v: i64, bits: u32) -> i64 {
    let sign_bit = 1i64 << (bits - 1);
    let mask = (1i64 << bits) - 1;
    let x = v & mask;
    if (x & sign_bit) != 0 { x - (1i64 << bits) } else { x }
}
fn emit32(ram: &mut [i64], pc: &mut usize, insn: i64) {
    let addr = *pc;
    let w = to_u32(insn);
    ram[addr] = w & 255;
    ram[addr + 1] = (w >> 8) & 255;
    ram[addr + 2] = (w >> 16) & 255;
    ram[addr + 3] = (w >> 24) & 255;
    *pc = addr + 4;
}
fn enc_r(f7: i64, rs2: i64, rs1: i64, f3: i64, rd: i64, op: i64) -> i64 {
    ((f7 & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
fn enc_i(imm: i64, rs1: i64, f3: i64, rd: i64, op: i64) -> i64 {
    ((imm & 4095) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
fn enc_s(imm: i64, rs2: i64, rs1: i64, f3: i64, op: i64) -> i64 {
    let im = imm & 4095;
    (((im >> 5) & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((im & 31) << 7) | (op & 127)
}
fn enc_b(off: i64, rs2: i64, rs1: i64, f3: i64) -> i64 {
    let im = off & 8191;
    (((im >> 12) & 1) << 31) | (((im >> 5) & 63) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((im >> 1) & 15) << 8) | (((im >> 11) & 1) << 7) | 99
}
fn enc_u(imm20: i64, rd: i64, op: i64) -> i64 {
    ((imm20 & 1048575) << 12) | ((rd & 31) << 7) | (op & 127)
}
fn enc_j(off: i64, rd: i64) -> i64 {
    let im = off & 2097151;
    (((im >> 20) & 1) << 31) | (((im >> 1) & 1023) << 21) | (((im >> 11) & 1) << 20) | (((im >> 12) & 255) << 12) | ((rd & 31) << 7) | 111
}

fn main() {
    let mut ram = vec![0i64; 65536];
    let mut pc_w = 0usize;
    emit32(&mut ram, &mut pc_w, enc_i(0, 0, 0, 10, 19));
    emit32(&mut ram, &mut pc_w, enc_u(2, 11, 55));
    emit32(&mut ram, &mut pc_w, enc_i(128, 0, 0, 12, 19));
    emit32(&mut ram, &mut pc_w, enc_i(0, 0, 0, 13, 19));
    emit32(&mut ram, &mut pc_w, enc_i(90, 0, 0, 14, 19));
    emit32(&mut ram, &mut pc_w, enc_u(74565, 15, 55));
    emit32(&mut ram, &mut pc_w, enc_i(1656, 15, 0, 15, 19));
    emit32(&mut ram, &mut pc_w, enc_u(406, 28, 55));
    emit32(&mut ram, &mut pc_w, enc_i(1549, 28, 0, 28, 19));
    emit32(&mut ram, &mut pc_w, enc_i(1013, 0, 0, 29, 19));

    let round_loop_pc = pc_w;
    emit32(&mut ram, &mut pc_w, enc_i(0, 0, 0, 16, 19));
    let fill_loop_pc = pc_w;
    emit32(&mut ram, &mut pc_w, enc_i(13, 15, 1, 5, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(&mut ram, &mut pc_w, enc_i(17, 15, 5, 5, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(&mut ram, &mut pc_w, enc_i(5, 15, 1, 5, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 5, 15, 4, 15, 51));
    emit32(&mut ram, &mut pc_w, enc_r(0, 29, 15, 0, 15, 51));
    emit32(&mut ram, &mut pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(&mut ram, &mut pc_w, enc_s(0, 15, 6, 2, 35));
    emit32(&mut ram, &mut pc_w, enc_i(1, 16, 0, 16, 19));
    let cur = pc_w;
    emit32(&mut ram, &mut pc_w, enc_b(fill_loop_pc as i64 - cur as i64, 12, 16, 4));

    emit32(&mut ram, &mut pc_w, enc_i(1, 0, 0, 16, 19));
    let sort_outer_pc = pc_w;
    let sort_outer_bge_pc = pc_w;
    emit32(&mut ram, &mut pc_w, 0);
    emit32(&mut ram, &mut pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(&mut ram, &mut pc_w, enc_i(0, 6, 2, 7, 3));
    emit32(&mut ram, &mut pc_w, enc_i(-1, 16, 0, 17, 19));
    let sort_inner_pc = pc_w;
    let sort_inner_blt_pc = pc_w;
    emit32(&mut ram, &mut pc_w, 0);
    emit32(&mut ram, &mut pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(&mut ram, &mut pc_w, enc_i(0, 8, 2, 9, 3));
    let sort_inner_cmp_pc = pc_w;
    emit32(&mut ram, &mut pc_w, 0);
    emit32(&mut ram, &mut pc_w, enc_s(4, 9, 8, 2, 35));
    emit32(&mut ram, &mut pc_w, enc_i(-1, 17, 0, 17, 19));
    let cur = pc_w;
    emit32(&mut ram, &mut pc_w, enc_j(sort_inner_pc as i64 - cur as i64, 0));
    let inner_done_pc = pc_w;
    emit32(&mut ram, &mut pc_w, enc_i(2, 17, 1, 8, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 8, 11, 0, 8, 51));
    emit32(&mut ram, &mut pc_w, enc_s(4, 7, 8, 2, 35));
    emit32(&mut ram, &mut pc_w, enc_i(1, 16, 0, 16, 19));
    let cur = pc_w;
    emit32(&mut ram, &mut pc_w, enc_j(sort_outer_pc as i64 - cur as i64, 0));

    let sort_done_pc = pc_w;
    let mut tmp_pc = sort_outer_bge_pc;
    emit32(&mut ram, &mut tmp_pc, enc_b(sort_done_pc as i64 - sort_outer_bge_pc as i64, 12, 16, 5));
    tmp_pc = sort_inner_blt_pc;
    emit32(&mut ram, &mut tmp_pc, enc_b(inner_done_pc as i64 - sort_inner_blt_pc as i64, 0, 17, 4));
    tmp_pc = sort_inner_cmp_pc;
    emit32(&mut ram, &mut tmp_pc, enc_b(inner_done_pc as i64 - sort_inner_cmp_pc as i64, 9, 7, 5));

    emit32(&mut ram, &mut pc_w, enc_i(0, 0, 0, 16, 19));
    let hash_loop_pc = pc_w;
    emit32(&mut ram, &mut pc_w, enc_i(2, 16, 1, 6, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 6, 11, 0, 6, 51));
    emit32(&mut ram, &mut pc_w, enc_i(0, 6, 2, 5, 3));
    emit32(&mut ram, &mut pc_w, enc_i(1, 6, 4, 7, 3));
    emit32(&mut ram, &mut pc_w, enc_i(2, 6, 1, 8, 3));
    emit32(&mut ram, &mut pc_w, enc_r(0, 7, 5, 4, 5, 51));
    emit32(&mut ram, &mut pc_w, enc_r(0, 8, 5, 0, 5, 51));
    emit32(&mut ram, &mut pc_w, enc_i(5, 10, 1, 9, 19));
    emit32(&mut ram, &mut pc_w, enc_r(0, 10, 9, 0, 10, 51));
    emit32(&mut ram, &mut pc_w, enc_r(0, 5, 10, 4, 10, 51));
    emit32(&mut ram, &mut pc_w, enc_i(1, 16, 0, 16, 19));
    let cur = pc_w;
    emit32(&mut ram, &mut pc_w, enc_b(hash_loop_pc as i64 - cur as i64, 12, 16, 4));

    emit32(&mut ram, &mut pc_w, enc_i(1, 13, 0, 13, 19));
    let cur = pc_w;
    emit32(&mut ram, &mut pc_w, enc_b(round_loop_pc as i64 - cur as i64, 14, 13, 4));
    emit32(&mut ram, &mut pc_w, 1048691);

    let mut reg = [0i64; 32];
    let mut pc = 0usize;
    let mut inst_count: i64 = 0;

    loop {
        let insn = ram[pc] | (ram[pc + 1] << 8) | (ram[pc + 2] << 16) | (ram[pc + 3] << 24);
        inst_count += 1;
        let op = insn & 127;
        let rd = ((insn >> 7) & 31) as usize;
        let f3 = (insn >> 12) & 7;
        let rs1 = ((insn >> 15) & 31) as usize;
        let rs2 = ((insn >> 20) & 31) as usize;
        let f7 = (insn >> 25) & 127;
        let mut next_pc = pc + 4;

        match op {
            55 => if rd != 0 { reg[rd] = to_u32(insn & 4294963200); },
            23 => if rd != 0 { reg[rd] = to_u32(pc as i64 + (insn & 4294963200)); },
            111 => {
                let imm_j = (((insn >> 31) & 1) << 20) | (((insn >> 12) & 255) << 12) | (((insn >> 20) & 1) << 11) | (((insn >> 21) & 1023) << 1);
                let off = sext(imm_j, 21);
                if rd != 0 { reg[rd] = to_u32(next_pc as i64); }
                next_pc = to_u32(pc as i64 + off) as usize;
            }
            103 => {
                let imm = sext(insn >> 20, 12);
                let t = (to_u32(reg[rs1] + imm) & 4294967294) as usize;
                if rd != 0 { reg[rd] = to_u32(next_pc as i64); }
                next_pc = t;
            }
            99 => {
                let imm_b = (((insn >> 31) & 1) << 12) | (((insn >> 7) & 1) << 11) | (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1);
                let off = sext(imm_b, 13);
                let (v1, v2) = (reg[rs1], reg[rs2]);
                let taken = match f3 {
                    0 => v1 == v2,
                    1 => v1 != v2,
                    4 => to_s32(v1) < to_s32(v2),
                    5 => to_s32(v1) >= to_s32(v2),
                    6 => v1 < v2,
                    7 => v1 >= v2,
                    _ => false,
                };
                if taken { next_pc = to_u32(pc as i64 + off) as usize; }
            }
            3 => {
                let imm = sext(insn >> 20, 12);
                let addr = ((reg[rs1] + imm) & 65535) as usize;
                let val = match f3 {
                    0 => to_u32(sext(ram[addr], 8)),
                    1 => to_u32(sext(ram[addr] | (ram[addr + 1] << 8), 16)),
                    2 => ram[addr] | (ram[addr + 1] << 8) | (ram[addr + 2] << 16) | (ram[addr + 3] << 24),
                    4 => ram[addr],
                    5 => ram[addr] | (ram[addr + 1] << 8),
                    _ => 0,
                };
                if rd != 0 { reg[rd] = val; }
            }
            35 => {
                let imm_s = (((insn >> 25) & 127) << 5) | ((insn >> 7) & 31);
                let imm = sext(imm_s, 12);
                let addr = ((reg[rs1] + imm) & 65535) as usize;
                let v = reg[rs2];
                match f3 {
                    0 => ram[addr] = v & 255,
                    1 => { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255; }
                    2 => { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255; ram[addr + 2] = (v >> 16) & 255; ram[addr + 3] = (v >> 24) & 255; }
                    _ => {}
                }
            }
            19 => {
                let imm = sext(insn >> 20, 12);
                let v1 = reg[rs1];
                let sh = ((insn >> 20) & 31) as u32;
                let res = match f3 {
                    0 => to_u32(v1 + imm),
                    2 => if to_s32(v1) < imm { 1 } else { 0 },
                    3 => if v1 < to_u32(imm) { 1 } else { 0 },
                    4 => to_u32(v1 ^ imm),
                    6 => to_u32(v1 | imm),
                    7 => to_u32(v1 & imm),
                    1 => to_u32(v1 << sh),
                    5 => if (f7 & 32) != 0 { to_u32(to_s32(v1) >> sh) } else { v1 >> sh },
                    _ => 0,
                };
                if rd != 0 { reg[rd] = res; }
            }
            51 => {
                let (v1, v2) = (reg[rs1], reg[rs2]);
                let sh = (v2 & 31) as u32;
                let res = match f3 {
                    0 => if (f7 & 32) != 0 { to_u32(v1 - v2) } else { to_u32(v1 + v2) },
                    1 => to_u32(v1 << sh),
                    2 => if to_s32(v1) < to_s32(v2) { 1 } else { 0 },
                    3 => if v1 < v2 { 1 } else { 0 },
                    4 => to_u32(v1 ^ v2),
                    5 => if (f7 & 32) != 0 { to_u32(to_s32(v1) >> sh) } else { v1 >> sh },
                    6 => to_u32(v1 | v2),
                    7 => to_u32(v1 & v2),
                    _ => 0,
                };
                if rd != 0 { reg[rd] = res; }
            }
            115 => break,
            _ => {}
        }
        reg[0] = 0;
        pc = next_pc;
    }
    println!("{}\n{}", inst_count, reg[10]);
}
