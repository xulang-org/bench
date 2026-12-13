package main

import "fmt"

const (
	modV       int64 = 1000000007
	opConst    int64 = 0
	opLocalGet int64 = 1
	opLocalSet int64 = 2
	opLocalTee int64 = 3
	opAdd      int64 = 4
	opSub      int64 = 5
	opMul      int64 = 6
	opDivS     int64 = 7
	opRemS     int64 = 8
	opAnd      int64 = 9
	opOr       int64 = 10
	opXor      int64 = 11
	opShl      int64 = 12
	opShrS     int64 = 13
	opLtS      int64 = 14
	opLeS      int64 = 15
	opEq       int64 = 16
	opNe       int64 = 17
	opLoad     int64 = 18
	opStore    int64 = 19
	opBr       int64 = 20
	opBrIf     int64 = 21
	opCall     int64 = 22
	opReturn   int64 = 23
)

func main() {
	var ops []int64
	var args []int64
	emit := func(op, arg int64) int64 {
		idx := int64(len(ops))
		ops = append(ops, op)
		args = append(args, arg)
		return idx
	}

	var fnStart [3]int64
	fnNparams := [3]int64{1, 3, 2}
	fnNlocals := [3]int64{5, 5, 5}

	fnStart[0] = int64(len(ops))
	emit(opConst, 0); emit(opLocalSet, 1)
	lblInit := int64(len(ops))
	emit(opLocalGet, 1); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
	brInitEnd := emit(opBrIf, 0)
	emit(opLocalGet, 1); emit(opConst, 1); emit(opStore, 0)
	emit(opLocalGet, 1); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 1)
	emit(opBr, lblInit)
	args[brInitEnd] = int64(len(ops))
	emit(opConst, 0); emit(opConst, 0); emit(opStore, 0)
	emit(opConst, 1); emit(opConst, 0); emit(opStore, 0)
	emit(opConst, 2); emit(opLocalSet, 4)
	lblOuter := int64(len(ops))
	emit(opLocalGet, 4); emit(opLocalGet, 4); emit(opMul, 0); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
	brOuterEnd := emit(opBrIf, 0)
	emit(opLocalGet, 4); emit(opLoad, 0); emit(opConst, 0); emit(opEq, 0)
	brSkipMark := emit(opBrIf, 0)
	emit(opLocalGet, 4); emit(opLocalGet, 4); emit(opMul, 0); emit(opLocalSet, 2)
	lblInner := int64(len(ops))
	emit(opLocalGet, 2); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
	brInnerEnd := emit(opBrIf, 0)
	emit(opLocalGet, 2); emit(opConst, 0); emit(opStore, 0)
	emit(opLocalGet, 2); emit(opLocalGet, 4); emit(opAdd, 0); emit(opLocalSet, 2)
	emit(opBr, lblInner)
	args[brInnerEnd] = int64(len(ops))
	args[brSkipMark] = int64(len(ops))
	emit(opLocalGet, 4); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 4)
	emit(opBr, lblOuter)
	args[brOuterEnd] = int64(len(ops))
	emit(opConst, 0); emit(opLocalSet, 3)
	emit(opConst, 2); emit(opLocalSet, 1)
	lblSum := int64(len(ops))
	emit(opLocalGet, 1); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
	brSumEnd := emit(opBrIf, 0)
	emit(opLocalGet, 1); emit(opLoad, 0); emit(opConst, 0); emit(opEq, 0)
	brNotPrime := emit(opBrIf, 0)
	emit(opLocalGet, 3); emit(opConst, 31); emit(opMul, 0); emit(opLocalGet, 1); emit(opAdd, 0)
	emit(opConst, modV); emit(opRemS, 0); emit(opLocalSet, 3)
	args[brNotPrime] = int64(len(ops))
	emit(opLocalGet, 1); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 1)
	emit(opBr, lblSum)
	args[brSumEnd] = int64(len(ops))
	emit(opLocalGet, 3); emit(opReturn, 0)

	fnStart[1] = int64(len(ops))
	emit(opLocalGet, 1); emit(opConst, 0); emit(opNe, 0)
	brRec := emit(opBrIf, 0)
	emit(opConst, 1); emit(opReturn, 0)
	args[brRec] = int64(len(ops))
	emit(opLocalGet, 0)
	emit(opLocalGet, 1); emit(opConst, 1); emit(opShrS, 0)
	emit(opLocalGet, 2)
	emit(opCall, 1)
	emit(opLocalTee, 3)
	emit(opLocalGet, 3); emit(opMul, 0); emit(opLocalGet, 2); emit(opRemS, 0); emit(opLocalSet, 4)
	emit(opLocalGet, 1); emit(opConst, 1); emit(opAnd, 0); emit(opConst, 0); emit(opEq, 0)
	brEven := emit(opBrIf, 0)
	emit(opLocalGet, 4); emit(opLocalGet, 0); emit(opMul, 0); emit(opLocalGet, 2); emit(opRemS, 0); emit(opLocalSet, 4)
	args[brEven] = int64(len(ops))
	emit(opLocalGet, 4); emit(opReturn, 0)

	fnStart[2] = int64(len(ops))
	emit(opConst, 0); emit(opLocalSet, 3)
	emit(opConst, 0); emit(opLocalSet, 2)
	lblDrv := int64(len(ops))
	emit(opLocalGet, 2); emit(opLocalGet, 1); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
	brDrvEnd := emit(opBrIf, 0)
	emit(opConst, 512); emit(opLocalGet, 2); emit(opConst, 17); emit(opMul, 0); emit(opLocalGet, 0); emit(opAdd, 0); emit(opConst, 511); emit(opAnd, 0); emit(opAdd, 0)
	emit(opCall, 0)
	emit(opLocalSet, 4)
	emit(opLocalGet, 4); emit(opLocalGet, 2); emit(opConst, 131); emit(opMul, 0); emit(opConst, 7); emit(opAdd, 0); emit(opXor, 0)
	emit(opConst, 1000003); emit(opRemS, 0); emit(opConst, 3); emit(opAdd, 0)
	emit(opConst, 25); emit(opLocalGet, 2); emit(opConst, 31); emit(opAnd, 0); emit(opAdd, 0)
	emit(opConst, modV)
	emit(opCall, 1)
	emit(opLocalGet, 4); emit(opAdd, 0)
	emit(opLocalGet, 3); emit(opConst, 37); emit(opMul, 0); emit(opAdd, 0)
	emit(opConst, modV); emit(opRemS, 0); emit(opLocalSet, 3)
	emit(opLocalGet, 2); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 2)
	emit(opBr, lblDrv)
	args[brDrvEnd] = int64(len(ops))
	emit(opLocalGet, 3); emit(opReturn, 0)

	var stack [1024]int64
	var localsMem [1024]int64
	var mem [2048]int64
	var framePC [128]int64
	var frameBase [128]int64

	var sp, fp, base int64 = 0, 0, 0
	localsMem[0] = 19
	localsMem[1] = 140
	pc := fnStart[2]
	var steps int64 = 0
	var result int64 = 0

	running := true
	for running {
		op := ops[pc]
		arg := args[pc]
		pc += 1
		steps += 1
		switch op {
		case opConst:
			stack[sp] = arg; sp += 1
		case opLocalGet:
			stack[sp] = localsMem[base+arg]; sp += 1
		case opLocalSet:
			sp -= 1; localsMem[base+arg] = stack[sp]
		case opLocalTee:
			localsMem[base+arg] = stack[sp-1]
		case opAdd:
			sp -= 1; stack[sp-1] += stack[sp]
		case opSub:
			sp -= 1; stack[sp-1] -= stack[sp]
		case opMul:
			sp -= 1; stack[sp-1] *= stack[sp]
		case opDivS:
			sp -= 1; stack[sp-1] /= stack[sp]
		case opRemS:
			sp -= 1; stack[sp-1] %= stack[sp]
		case opAnd:
			sp -= 1; stack[sp-1] &= stack[sp]
		case opOr:
			sp -= 1; stack[sp-1] |= stack[sp]
		case opXor:
			sp -= 1; stack[sp-1] ^= stack[sp]
		case opShl:
			sp -= 1; stack[sp-1] <<= uint(stack[sp] & 63)
		case opShrS:
			sp -= 1; stack[sp-1] >>= uint(stack[sp] & 63)
		case opLtS:
			sp -= 1
			if stack[sp-1] < stack[sp] { stack[sp-1] = 1 } else { stack[sp-1] = 0 }
		case opLeS:
			sp -= 1
			if stack[sp-1] <= stack[sp] { stack[sp-1] = 1 } else { stack[sp-1] = 0 }
		case opEq:
			sp -= 1
			if stack[sp-1] == stack[sp] { stack[sp-1] = 1 } else { stack[sp-1] = 0 }
		case opNe:
			sp -= 1
			if stack[sp-1] != stack[sp] { stack[sp-1] = 1 } else { stack[sp-1] = 0 }
		case opLoad:
			stack[sp-1] = mem[stack[sp-1]]
		case opStore:
			sp -= 2; mem[stack[sp]] = stack[sp+1]
		case opBr:
			pc = arg
		case opBrIf:
			sp -= 1
			if stack[sp] != 0 { pc = arg }
		case opCall:
			npar := fnNparams[arg]
			nloc := fnNlocals[arg]
			framePC[fp] = pc
			frameBase[fp] = base
			fp += 1
			newBase := base + 8
			k := npar - 1
			for k >= 0 { sp -= 1; localsMem[newBase+k] = stack[sp]; k -= 1 }
			k = npar
			for k < nloc { localsMem[newBase+k] = 0; k += 1 }
			base = newBase
			pc = fnStart[arg]
		case opReturn:
			if fp == 0 {
				result = stack[sp-1]
				running = false
			} else {
				fp -= 1
				pc = framePC[fp]
				base = frameBase[fp]
			}
		}
	}
	fmt.Printf("%d\n%d\n", steps, result)
}
