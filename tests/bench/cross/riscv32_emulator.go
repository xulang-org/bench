package main

import "fmt"

func toU32(v int64) int64 { return v & 4294967295 }

func toS32(v int64) int64 {
	x := v & 4294967295
	if x >= 2147483648 {
		return x - 4294967296
	}
	return x
}

func sext(v int64, bits uint) int64 {
	signBit := int64(1) << (bits - 1)
	mask := (int64(1) << bits) - 1
	x := v & mask
	if (x & signBit) != 0 {
		return x - (int64(1) << bits)
	}
	return x
}

func emit32(ram []int64, pc *int, insn int64) {
	addr := *pc
	w := toU32(insn)
	ram[addr] = w & 255
	ram[addr+1] = (w >> 8) & 255
	ram[addr+2] = (w >> 16) & 255
	ram[addr+3] = (w >> 24) & 255
	*pc = addr + 4
}

func encR(f7, rs2, rs1, f3, rd, op int64) int64 {
	return ((f7 & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encI(imm, rs1, f3, rd, op int64) int64 {
	return ((imm & 4095) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encS(imm, rs2, rs1, f3, op int64) int64 {
	im := imm & 4095
	return (((im >> 5) & 127) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((im & 31) << 7) | (op & 127)
}
func encB(off, rs2, rs1, f3 int64) int64 {
	im := off & 8191
	return (((im >> 12) & 1) << 31) | (((im >> 5) & 63) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((im >> 1) & 15) << 8) | (((im >> 11) & 1) << 7) | 99
}
func encU(imm20, rd, op int64) int64 {
	return ((imm20 & 1048575) << 12) | ((rd & 31) << 7) | (op & 127)
}
func encJ(off, rd int64) int64 {
	im := off & 2097151
	return (((im >> 20) & 1) << 31) | (((im >> 1) & 1023) << 21) | (((im >> 11) & 1) << 20) | (((im >> 12) & 255) << 12) | ((rd & 31) << 7) | 111
}

func main() {
	ram := make([]int64, 65536)
	pcW := 0
	emit32(ram, &pcW, encI(0, 0, 0, 10, 19))
	emit32(ram, &pcW, encU(2, 11, 55))
	emit32(ram, &pcW, encI(128, 0, 0, 12, 19))
	emit32(ram, &pcW, encI(0, 0, 0, 13, 19))
	emit32(ram, &pcW, encI(90, 0, 0, 14, 19))
	emit32(ram, &pcW, encU(74565, 15, 55))
	emit32(ram, &pcW, encI(1656, 15, 0, 15, 19))
	emit32(ram, &pcW, encU(406, 28, 55))
	emit32(ram, &pcW, encI(1549, 28, 0, 28, 19))
	emit32(ram, &pcW, encI(1013, 0, 0, 29, 19))

	roundLoopPC := pcW
	emit32(ram, &pcW, encI(0, 0, 0, 16, 19))
	fillLoopPC := pcW
	emit32(ram, &pcW, encI(13, 15, 1, 5, 19))
	emit32(ram, &pcW, encR(0, 5, 15, 4, 15, 51))
	emit32(ram, &pcW, encI(17, 15, 5, 5, 19))
	emit32(ram, &pcW, encR(0, 5, 15, 4, 15, 51))
	emit32(ram, &pcW, encI(5, 15, 1, 5, 19))
	emit32(ram, &pcW, encR(0, 5, 15, 4, 15, 51))
	emit32(ram, &pcW, encR(0, 29, 15, 0, 15, 51))
	emit32(ram, &pcW, encI(2, 16, 1, 6, 19))
	emit32(ram, &pcW, encR(0, 6, 11, 0, 6, 51))
	emit32(ram, &pcW, encS(0, 15, 6, 2, 35))
	emit32(ram, &pcW, encI(1, 16, 0, 16, 19))
	emit32(ram, &pcW, encB(int64(fillLoopPC-pcW), 12, 16, 4))

	emit32(ram, &pcW, encI(1, 0, 0, 16, 19))
	sortOuterPC := pcW
	sortOuterBgePC := pcW
	emit32(ram, &pcW, 0)
	emit32(ram, &pcW, encI(2, 16, 1, 6, 19))
	emit32(ram, &pcW, encR(0, 6, 11, 0, 6, 51))
	emit32(ram, &pcW, encI(0, 6, 2, 7, 3))
	emit32(ram, &pcW, encI(-1, 16, 0, 17, 19))
	sortInnerPC := pcW
	sortInnerBltPC := pcW
	emit32(ram, &pcW, 0)
	emit32(ram, &pcW, encI(2, 17, 1, 8, 19))
	emit32(ram, &pcW, encR(0, 8, 11, 0, 8, 51))
	emit32(ram, &pcW, encI(0, 8, 2, 9, 3))
	sortInnerCmpPC := pcW
	emit32(ram, &pcW, 0)
	emit32(ram, &pcW, encS(4, 9, 8, 2, 35))
	emit32(ram, &pcW, encI(-1, 17, 0, 17, 19))
	emit32(ram, &pcW, encJ(int64(sortInnerPC-pcW), 0))
	innerDonePC := pcW
	emit32(ram, &pcW, encI(2, 17, 1, 8, 19))
	emit32(ram, &pcW, encR(0, 8, 11, 0, 8, 51))
	emit32(ram, &pcW, encS(4, 7, 8, 2, 35))
	emit32(ram, &pcW, encI(1, 16, 0, 16, 19))
	emit32(ram, &pcW, encJ(int64(sortOuterPC-pcW), 0))

	sortDonePC := pcW
	tmpPC := sortOuterBgePC
	emit32(ram, &tmpPC, encB(int64(sortDonePC-sortOuterBgePC), 12, 16, 5))
	tmpPC = sortInnerBltPC
	emit32(ram, &tmpPC, encB(int64(innerDonePC-sortInnerBltPC), 0, 17, 4))
	tmpPC = sortInnerCmpPC
	emit32(ram, &tmpPC, encB(int64(innerDonePC-sortInnerCmpPC), 9, 7, 5))

	emit32(ram, &pcW, encI(0, 0, 0, 16, 19))
	hashLoopPC := pcW
	emit32(ram, &pcW, encI(2, 16, 1, 6, 19))
	emit32(ram, &pcW, encR(0, 6, 11, 0, 6, 51))
	emit32(ram, &pcW, encI(0, 6, 2, 5, 3))
	emit32(ram, &pcW, encI(1, 6, 4, 7, 3))
	emit32(ram, &pcW, encI(2, 6, 1, 8, 3))
	emit32(ram, &pcW, encR(0, 7, 5, 4, 5, 51))
	emit32(ram, &pcW, encR(0, 8, 5, 0, 5, 51))
	emit32(ram, &pcW, encI(5, 10, 1, 9, 19))
	emit32(ram, &pcW, encR(0, 10, 9, 0, 10, 51))
	emit32(ram, &pcW, encR(0, 5, 10, 4, 10, 51))
	emit32(ram, &pcW, encI(1, 16, 0, 16, 19))
	emit32(ram, &pcW, encB(int64(hashLoopPC-pcW), 12, 16, 4))

	emit32(ram, &pcW, encI(1, 13, 0, 13, 19))
	emit32(ram, &pcW, encB(int64(roundLoopPC-pcW), 14, 13, 4))
	emit32(ram, &pcW, 1048691)

	var reg [32]int64
	var pc, instCount int64
	for {
		insn := ram[pc] | (ram[pc+1] << 8) | (ram[pc+2] << 16) | (ram[pc+3] << 24)
		instCount++
		op := insn & 127
		rd := (insn >> 7) & 31
		f3 := (insn >> 12) & 7
		rs1 := (insn >> 15) & 31
		rs2 := (insn >> 20) & 31
		f7 := (insn >> 25) & 127
		nextPC := pc + 4

		switch op {
		case 55:
			if rd != 0 {
				reg[rd] = toU32(insn & 4294963200)
			}
		case 23:
			if rd != 0 {
				reg[rd] = toU32(pc + (insn & 4294963200))
			}
		case 111:
			immJ := ((insn >> 31) & 1) << 20 | ((insn >> 12) & 255) << 12 | ((insn >> 20) & 1) << 11 | ((insn >> 21) & 1023) << 1
			off := sext(immJ, 21)
			if rd != 0 {
				reg[rd] = toU32(nextPC)
			}
			nextPC = toU32(pc + off)
		case 103:
			imm := sext(insn>>20, 12)
			t := toU32(reg[rs1]+imm) & 4294967294
			if rd != 0 {
				reg[rd] = toU32(nextPC)
			}
			nextPC = t
		case 99:
			immB := (((insn >> 31) & 1) << 12) | (((insn >> 7) & 1) << 11) | (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1)
			off := sext(immB, 13)
			v1, v2 := reg[rs1], reg[rs2]
			taken := false
			switch f3 {
			case 0:
				taken = v1 == v2
			case 1:
				taken = v1 != v2
			case 4:
				taken = toS32(v1) < toS32(v2)
			case 5:
				taken = toS32(v1) >= toS32(v2)
			case 6:
				taken = v1 < v2
			case 7:
				taken = v1 >= v2
			}
			if taken {
				nextPC = toU32(pc + off)
			}
		case 3:
			imm := sext(insn>>20, 12)
			addr := (reg[rs1] + imm) & 65535
			var val int64
			switch f3 {
			case 0:
				val = toU32(sext(ram[addr], 8))
			case 1:
				val = toU32(sext(ram[addr]|(ram[addr+1]<<8), 16))
			case 2:
				val = ram[addr] | (ram[addr+1] << 8) | (ram[addr+2] << 16) | (ram[addr+3] << 24)
			case 4:
				val = ram[addr]
			case 5:
				val = ram[addr] | (ram[addr+1] << 8)
			}
			if rd != 0 {
				reg[rd] = val
			}
		case 35:
			immS := (((insn >> 25) & 127) << 5) | ((insn >> 7) & 31)
			imm := sext(immS, 12)
			addr := (reg[rs1] + imm) & 65535
			v := reg[rs2]
			switch f3 {
			case 0:
				ram[addr] = v & 255
			case 1:
				ram[addr] = v & 255
				ram[addr+1] = (v >> 8) & 255
			case 2:
				ram[addr] = v & 255
				ram[addr+1] = (v >> 8) & 255
				ram[addr+2] = (v >> 16) & 255
				ram[addr+3] = (v >> 24) & 255
			}
		case 19:
			imm := sext(insn>>20, 12)
			v1 := reg[rs1]
			sh := uint((insn >> 20) & 31)
			var res int64
			switch f3 {
			case 0:
				res = toU32(v1 + imm)
			case 2:
				if toS32(v1) < imm { res = 1 }
			case 3:
				if v1 < toU32(imm) { res = 1 }
			case 4:
				res = toU32(v1 ^ imm)
			case 6:
				res = toU32(v1 | imm)
			case 7:
				res = toU32(v1 & imm)
			case 1:
				res = toU32(v1 << sh)
			case 5:
				if (f7 & 32) != 0 {
					res = toU32(toS32(v1) >> sh)
				} else {
					res = v1 >> sh
				}
			}
			if rd != 0 {
				reg[rd] = res
			}
		case 51:
			v1, v2 := reg[rs1], reg[rs2]
			sh := uint(v2 & 31)
			var res int64
			switch f3 {
			case 0:
				if (f7 & 32) != 0 { res = toU32(v1 - v2) } else { res = toU32(v1 + v2) }
			case 1:
				res = toU32(v1 << sh)
			case 2:
				if toS32(v1) < toS32(v2) { res = 1 }
			case 3:
				if v1 < v2 { res = 1 }
			case 4:
				res = toU32(v1 ^ v2)
			case 5:
				if (f7 & 32) != 0 { res = toU32(toS32(v1) >> sh) } else { res = v1 >> sh }
			case 6:
				res = toU32(v1 | v2)
			case 7:
				res = toU32(v1 & v2)
			}
			if rd != 0 {
				reg[rd] = res
			}
		case 115:
			goto done
		}
		reg[0] = 0
		pc = nextPC
	}
done:
	fmt.Printf("%d\n%d\n", instCount, reg[10])
}
