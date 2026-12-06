func toU32(_ v: Int64) -> Int64 { return v & 4294967295 }
func toS32(_ v: Int64) -> Int64 {
    let x = v & 4294967295
    return (x >= 2147483648) ? (x - 4294967296) : x
}
func sext(_ v: Int64, _ bits: Int) -> Int64 {
    let signBit = Int64(1) << (bits - 1)
    let mask = (Int64(1) << bits) - 1
    let x = v & mask
    return ((x & signBit) != 0) ? (x - (Int64(1) << bits)) : x
}
func emit32(_ ram: inout [Int64], _ pc: inout Int, _ insn: Int64) {
    let addr = pc
    let w = toU32(insn)
    ram[addr] = w & 255
    ram[addr + 1] = (w >> 8) & 255
    ram[addr + 2] = (w >> 16) & 255
    ram[addr + 3] = (w >> 24) & 255
    pc = addr + 4
}
func encR(_ f7: Int64, _ rs2: Int64, _ rs1: Int64, _ f3: Int64, _ rd: Int64, _ op: Int64) -> Int64 {
    return ((f7 & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encI(_ imm: Int64, _ rs1: Int64, _ f3: Int64, _ rd: Int64, _ op: Int64) -> Int64 {
    return ((imm & 4095) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encS(_ imm: Int64, _ rs2: Int64, _ rs1: Int64, _ f3: Int64, _ op: Int64) -> Int64 {
    let im = imm & 4095
    return (((im >> 5) & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((im & 31) << 7) | (op & 127)
}
func encB(_ off: Int64, _ rs2: Int64, _ rs1: Int64, _ f3: Int64) -> Int64 {
    let im = off & 8191
    return (((im >> 12) & 1) << 31) | (((im >> 5) & 63) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((im >> 1) & 15) << 8) | (((im >> 11) & 1) << 7) | 99
}
func encU(_ imm20: Int64, _ rd: Int64, _ op: Int64) -> Int64 {
    return ((imm20 & 1048575) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encJ(_ off: Int64, _ rd: Int64) -> Int64 {
    let im = off & 2097151
    return (((im >> 20) & 1) << 31) | (((im >> 1) & 1023) << 21) | (((im >> 11) & 1) << 20) | (((im >> 12) & 255) << 12) | ((rd & 31) << 7) | 111
}

func run() {
    var ram = [Int64](repeating: 0, count: 65536)
    var pcW = 0
    emit32(&ram, &pcW, encI(0, 0, 0, 10, 19))
    emit32(&ram, &pcW, encU(2, 11, 55))
    emit32(&ram, &pcW, encI(128, 0, 0, 12, 19))
    emit32(&ram, &pcW, encI(0, 0, 0, 13, 19))
    emit32(&ram, &pcW, encI(90, 0, 0, 14, 19))
    emit32(&ram, &pcW, encU(74565, 15, 55))
    emit32(&ram, &pcW, encI(1656, 15, 0, 15, 19))
    emit32(&ram, &pcW, encU(406, 28, 55))
    emit32(&ram, &pcW, encI(1549, 28, 0, 28, 19))
    emit32(&ram, &pcW, encI(1013, 0, 0, 29, 19))

    let roundLoopPC = pcW
    emit32(&ram, &pcW, encI(0, 0, 0, 16, 19))
    let fillLoopPC = pcW
    emit32(&ram, &pcW, encI(13, 15, 1, 5, 19))
    emit32(&ram, &pcW, encR(0, 5, 15, 4, 15, 51))
    emit32(&ram, &pcW, encI(17, 15, 5, 5, 19))
    emit32(&ram, &pcW, encR(0, 5, 15, 4, 15, 51))
    emit32(&ram, &pcW, encI(5, 15, 1, 5, 19))
    emit32(&ram, &pcW, encR(0, 5, 15, 4, 15, 51))
    emit32(&ram, &pcW, encR(0, 29, 15, 0, 15, 51))
    emit32(&ram, &pcW, encI(2, 16, 1, 6, 19))
    emit32(&ram, &pcW, encR(0, 6, 11, 0, 6, 51))
    emit32(&ram, &pcW, encS(0, 15, 6, 2, 35))
    emit32(&ram, &pcW, encI(1, 16, 0, 16, 19))
    var cur = pcW
    emit32(&ram, &pcW, encB(Int64(fillLoopPC - cur), 12, 16, 4))

    emit32(&ram, &pcW, encI(1, 0, 0, 16, 19))
    let sortOuterPC = pcW, sortOuterBgePC = pcW
    emit32(&ram, &pcW, 0)
    emit32(&ram, &pcW, encI(2, 16, 1, 6, 19))
    emit32(&ram, &pcW, encR(0, 6, 11, 0, 6, 51))
    emit32(&ram, &pcW, encI(0, 6, 2, 7, 3))
    emit32(&ram, &pcW, encI(-1, 16, 0, 17, 19))
    let sortInnerPC = pcW, sortInnerBltPC = pcW
    emit32(&ram, &pcW, 0)
    emit32(&ram, &pcW, encI(2, 17, 1, 8, 19))
    emit32(&ram, &pcW, encR(0, 8, 11, 0, 8, 51))
    emit32(&ram, &pcW, encI(0, 8, 2, 9, 3))
    let sortInnerCmpPC = pcW
    emit32(&ram, &pcW, 0)
    emit32(&ram, &pcW, encS(4, 9, 8, 2, 35))
    emit32(&ram, &pcW, encI(-1, 17, 0, 17, 19))
    cur = pcW
    emit32(&ram, &pcW, encJ(Int64(sortInnerPC - cur), 0))
    let innerDonePC = pcW
    emit32(&ram, &pcW, encI(2, 17, 1, 8, 19))
    emit32(&ram, &pcW, encR(0, 8, 11, 0, 8, 51))
    emit32(&ram, &pcW, encS(4, 7, 8, 2, 35))
    emit32(&ram, &pcW, encI(1, 16, 0, 16, 19))
    cur = pcW
    emit32(&ram, &pcW, encJ(Int64(sortOuterPC - cur), 0))

    let sortDonePC = pcW
    var tmpPC = sortOuterBgePC
    emit32(&ram, &tmpPC, encB(Int64(sortDonePC - sortOuterBgePC), 12, 16, 5))
    tmpPC = sortInnerBltPC
    emit32(&ram, &tmpPC, encB(Int64(innerDonePC - sortInnerBltPC), 0, 17, 4))
    tmpPC = sortInnerCmpPC
    emit32(&ram, &tmpPC, encB(Int64(innerDonePC - sortInnerCmpPC), 9, 7, 5))

    emit32(&ram, &pcW, encI(0, 0, 0, 16, 19))
    let hashLoopPC = pcW
    emit32(&ram, &pcW, encI(2, 16, 1, 6, 19))
    emit32(&ram, &pcW, encR(0, 6, 11, 0, 6, 51))
    emit32(&ram, &pcW, encI(0, 6, 2, 5, 3))
    emit32(&ram, &pcW, encI(1, 6, 4, 7, 3))
    emit32(&ram, &pcW, encI(2, 6, 1, 8, 3))
    emit32(&ram, &pcW, encR(0, 7, 5, 4, 5, 51))
    emit32(&ram, &pcW, encR(0, 8, 5, 0, 5, 51))
    emit32(&ram, &pcW, encI(5, 10, 1, 9, 19))
    emit32(&ram, &pcW, encR(0, 10, 9, 0, 10, 51))
    emit32(&ram, &pcW, encR(0, 5, 10, 4, 10, 51))
    emit32(&ram, &pcW, encI(1, 16, 0, 16, 19))
    cur = pcW
    emit32(&ram, &pcW, encB(Int64(hashLoopPC - cur), 12, 16, 4))

    emit32(&ram, &pcW, encI(1, 13, 0, 13, 19))
    cur = pcW
    emit32(&ram, &pcW, encB(Int64(roundLoopPC - cur), 14, 13, 4))
    emit32(&ram, &pcW, 1048691)

    var reg = [Int64](repeating: 0, count: 32)
    var pc = 0
    var instCount: Int64 = 0

    while true {
        let insn = ram[pc] | (ram[pc + 1] << 8) | (ram[pc + 2] << 16) | (ram[pc + 3] << 24)
        instCount += 1
        let op = insn & 127
        let rd = Int((insn >> 7) & 31)
        let f3 = (insn >> 12) & 7
        let rs1 = Int((insn >> 15) & 31)
        let rs2 = Int((insn >> 20) & 31)
        let f7 = (insn >> 25) & 127
        var nextPC = pc + 4

        if op == 55 {
            if rd != 0 { reg[rd] = toU32(insn & 4294963200) }
        } else if op == 23 {
            if rd != 0 { reg[rd] = toU32(Int64(pc) + (insn & 4294963200)) }
        } else if op == 111 {
            let immJ = (((insn >> 31) & 1) << 20) | (((insn >> 12) & 255) << 12) | (((insn >> 20) & 1) << 11) | (((insn >> 21) & 1023) << 1)
            let off = sext(immJ, 21)
            if rd != 0 { reg[rd] = toU32(Int64(nextPC)) }
            nextPC = Int(toU32(Int64(pc) + off))
        } else if op == 103 {
            let imm = sext(insn >> 20, 12)
            let t = Int(toU32(reg[rs1] + imm) & 4294967294)
            if rd != 0 { reg[rd] = toU32(Int64(nextPC)) }
            nextPC = t
        } else if op == 99 {
            let immB = (((insn >> 31) & 1) << 12) | (((insn >> 7) & 1) << 11) | (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1)
            let off = sext(immB, 13)
            let v1 = reg[rs1], v2 = reg[rs2]
            var taken = false
            if f3 == 0 { taken = v1 == v2 }
            else if f3 == 1 { taken = v1 != v2 }
            else if f3 == 4 { taken = toS32(v1) < toS32(v2) }
            else if f3 == 5 { taken = toS32(v1) >= toS32(v2) }
            else if f3 == 6 { taken = v1 < v2 }
            else if f3 == 7 { taken = v1 >= v2 }
            if taken { nextPC = Int(toU32(Int64(pc) + off)) }
        } else if op == 3 {
            let imm = sext(insn >> 20, 12)
            let addr = Int((reg[rs1] + imm) & 65535)
            var val: Int64 = 0
            if f3 == 0 { val = toU32(sext(ram[addr], 8)) }
            else if f3 == 1 { val = toU32(sext(ram[addr] | (ram[addr + 1] << 8), 16)) }
            else if f3 == 2 { val = ram[addr] | (ram[addr + 1] << 8) | (ram[addr + 2] << 16) | (ram[addr + 3] << 24) }
            else if f3 == 4 { val = ram[addr] }
            else if f3 == 5 { val = ram[addr] | (ram[addr + 1] << 8) }
            if rd != 0 { reg[rd] = val }
        } else if op == 35 {
            let immS = (((insn >> 25) & 127) << 5) | ((insn >> 7) & 31)
            let imm = sext(immS, 12)
            let addr = Int((reg[rs1] + imm) & 65535)
            let v = reg[rs2]
            if f3 == 0 { ram[addr] = v & 255 }
            else if f3 == 1 { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255 }
            else if f3 == 2 { ram[addr] = v & 255; ram[addr + 1] = (v >> 8) & 255; ram[addr + 2] = (v >> 16) & 255; ram[addr + 3] = (v >> 24) & 255 }
        } else if op == 19 {
            let imm = sext(insn >> 20, 12)
            let v1 = reg[rs1]
            let sh = Int((insn >> 20) & 31)
            var res: Int64 = 0
            if f3 == 0 { res = toU32(v1 + imm) }
            else if f3 == 2 { if toS32(v1) < imm { res = 1 } }
            else if f3 == 3 { if v1 < toU32(imm) { res = 1 } }
            else if f3 == 4 { res = toU32(v1 ^ imm) }
            else if f3 == 6 { res = toU32(v1 | imm) }
            else if f3 == 7 { res = toU32(v1 & imm) }
            else if f3 == 1 { res = toU32(v1 << sh) }
            else if f3 == 5 { res = ((f7 & 32) != 0) ? toU32(toS32(v1) >> sh) : (v1 >> sh) }
            if rd != 0 { reg[rd] = res }
        } else if op == 51 {
            let v1 = reg[rs1], v2 = reg[rs2]
            let sh = Int(v2 & 31)
            var res: Int64 = 0
            if f3 == 0 { res = ((f7 & 32) != 0) ? toU32(v1 - v2) : toU32(v1 + v2) }
            else if f3 == 1 { res = toU32(v1 << sh) }
            else if f3 == 2 { if toS32(v1) < toS32(v2) { res = 1 } }
            else if f3 == 3 { if v1 < v2 { res = 1 } }
            else if f3 == 4 { res = toU32(v1 ^ v2) }
            else if f3 == 5 { res = ((f7 & 32) != 0) ? toU32(toS32(v1) >> sh) : (v1 >> sh) }
            else if f3 == 6 { res = toU32(v1 | v2) }
            else if f3 == 7 { res = toU32(v1 & v2) }
            if rd != 0 { reg[rd] = res }
        } else if op == 115 {
            break
        }
        reg[0] = 0
        pc = nextPC
    }
    print("\(instCount)\n\(reg[10])")
}

run()
