struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let opConst: Int64 = 0, opLocalGet: Int64 = 1, opLocalSet: Int64 = 2, opLocalTee: Int64 = 3
        let opAdd: Int64 = 4, opSub: Int64 = 5, opMul: Int64 = 6, opDivS: Int64 = 7, opRemS: Int64 = 8
        let opAnd: Int64 = 9, opOr: Int64 = 10, opXor: Int64 = 11, opShl: Int64 = 12, opShrS: Int64 = 13
        let opLtS: Int64 = 14, opLeS: Int64 = 15, opEq: Int64 = 16, opNe: Int64 = 17
        let opLoad: Int64 = 18, opStore: Int64 = 19, opBr: Int64 = 20, opBrIf: Int64 = 21
        let opCall: Int64 = 22, opReturn: Int64 = 23

        var ops: [Int64] = []
        var args: [Int64] = []
        @discardableResult func emit(_ op: Int64, _ arg: Int64) -> Int {
            let idx = ops.count
            ops.append(op)
            args.append(arg)
            return idx
        }

        var fnStart = [0, 0, 0]
        let fnNparams = [1, 3, 2]
        let fnNlocals = [5, 5, 5]

        fnStart[0] = ops.count
        emit(opConst, 0); emit(opLocalSet, 1)
        let lblInit = Int64(ops.count)
        emit(opLocalGet, 1); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
        let brInitEnd = emit(opBrIf, 0)
        emit(opLocalGet, 1); emit(opConst, 1); emit(opStore, 0)
        emit(opLocalGet, 1); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 1)
        emit(opBr, lblInit)
        args[brInitEnd] = Int64(ops.count)
        emit(opConst, 0); emit(opConst, 0); emit(opStore, 0)
        emit(opConst, 1); emit(opConst, 0); emit(opStore, 0)
        emit(opConst, 2); emit(opLocalSet, 4)
        let lblOuter = Int64(ops.count)
        emit(opLocalGet, 4); emit(opLocalGet, 4); emit(opMul, 0); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
        let brOuterEnd = emit(opBrIf, 0)
        emit(opLocalGet, 4); emit(opLoad, 0); emit(opConst, 0); emit(opEq, 0)
        let brSkipMark = emit(opBrIf, 0)
        emit(opLocalGet, 4); emit(opLocalGet, 4); emit(opMul, 0); emit(opLocalSet, 2)
        let lblInner = Int64(ops.count)
        emit(opLocalGet, 2); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
        let brInnerEnd = emit(opBrIf, 0)
        emit(opLocalGet, 2); emit(opConst, 0); emit(opStore, 0)
        emit(opLocalGet, 2); emit(opLocalGet, 4); emit(opAdd, 0); emit(opLocalSet, 2)
        emit(opBr, lblInner)
        args[brInnerEnd] = Int64(ops.count)
        args[brSkipMark] = Int64(ops.count)
        emit(opLocalGet, 4); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 4)
        emit(opBr, lblOuter)
        args[brOuterEnd] = Int64(ops.count)
        emit(opConst, 0); emit(opLocalSet, 3)
        emit(opConst, 2); emit(opLocalSet, 1)
        let lblSum = Int64(ops.count)
        emit(opLocalGet, 1); emit(opLocalGet, 0); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
        let brSumEnd = emit(opBrIf, 0)
        emit(opLocalGet, 1); emit(opLoad, 0); emit(opConst, 0); emit(opEq, 0)
        let brNotPrime = emit(opBrIf, 0)
        emit(opLocalGet, 3); emit(opConst, 31); emit(opMul, 0); emit(opLocalGet, 1); emit(opAdd, 0)
        emit(opConst, modV); emit(opRemS, 0); emit(opLocalSet, 3)
        args[brNotPrime] = Int64(ops.count)
        emit(opLocalGet, 1); emit(opConst, 1); emit(opAdd, 0); emit(opLocalSet, 1)
        emit(opBr, lblSum)
        args[brSumEnd] = Int64(ops.count)
        emit(opLocalGet, 3); emit(opReturn, 0)

        fnStart[1] = ops.count
        emit(opLocalGet, 1); emit(opConst, 0); emit(opNe, 0)
        let brRec = emit(opBrIf, 0)
        emit(opConst, 1); emit(opReturn, 0)
        args[brRec] = Int64(ops.count)
        emit(opLocalGet, 0)
        emit(opLocalGet, 1); emit(opConst, 1); emit(opShrS, 0)
        emit(opLocalGet, 2)
        emit(opCall, 1)
        emit(opLocalTee, 3)
        emit(opLocalGet, 3); emit(opMul, 0); emit(opLocalGet, 2); emit(opRemS, 0); emit(opLocalSet, 4)
        emit(opLocalGet, 1); emit(opConst, 1); emit(opAnd, 0); emit(opConst, 0); emit(opEq, 0)
        let brEven = emit(opBrIf, 0)
        emit(opLocalGet, 4); emit(opLocalGet, 0); emit(opMul, 0); emit(opLocalGet, 2); emit(opRemS, 0); emit(opLocalSet, 4)
        args[brEven] = Int64(ops.count)
        emit(opLocalGet, 4); emit(opReturn, 0)

        fnStart[2] = ops.count
        emit(opConst, 0); emit(opLocalSet, 3)
        emit(opConst, 0); emit(opLocalSet, 2)
        let lblDrv = Int64(ops.count)
        emit(opLocalGet, 2); emit(opLocalGet, 1); emit(opLtS, 0); emit(opConst, 0); emit(opEq, 0)
        let brDrvEnd = emit(opBrIf, 0)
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
        args[brDrvEnd] = Int64(ops.count)
        emit(opLocalGet, 3); emit(opReturn, 0)

        var stack = [Int64](repeating: 0, count: 1024)
        var localsMem = [Int64](repeating: 0, count: 1024)
        var mem = [Int64](repeating: 0, count: 2048)
        var framePC = [Int](repeating: 0, count: 128)
        var frameBase = [Int](repeating: 0, count: 128)

        var sp = 0, fp = 0, base = 0
        localsMem[0] = 19
        localsMem[1] = 140
        var pc = fnStart[2]
        var steps: Int64 = 0
        var result: Int64 = 0

        var running = true
        while running {
            let op = ops[pc]
            let arg = args[pc]
            pc += 1
            steps += 1
            switch op {
            case opConst: stack[sp] = arg; sp += 1
            case opLocalGet: stack[sp] = localsMem[base + Int(arg)]; sp += 1
            case opLocalSet: sp -= 1; localsMem[base + Int(arg)] = stack[sp]
            case opLocalTee: localsMem[base + Int(arg)] = stack[sp - 1]
            case opAdd: sp -= 1; stack[sp - 1] += stack[sp]
            case opSub: sp -= 1; stack[sp - 1] -= stack[sp]
            case opMul: sp -= 1; stack[sp - 1] *= stack[sp]
            case opDivS: sp -= 1; stack[sp - 1] /= stack[sp]
            case opRemS: sp -= 1; stack[sp - 1] %= stack[sp]
            case opAnd: sp -= 1; stack[sp - 1] &= stack[sp]
            case opOr: sp -= 1; stack[sp - 1] |= stack[sp]
            case opXor: sp -= 1; stack[sp - 1] ^= stack[sp]
            case opShl: sp -= 1; stack[sp - 1] <<= (stack[sp] & 63)
            case opShrS: sp -= 1; stack[sp - 1] >>= (stack[sp] & 63)
            case opLtS: sp -= 1; stack[sp - 1] = stack[sp - 1] < stack[sp] ? 1 : 0
            case opLeS: sp -= 1; stack[sp - 1] = stack[sp - 1] <= stack[sp] ? 1 : 0
            case opEq: sp -= 1; stack[sp - 1] = stack[sp - 1] == stack[sp] ? 1 : 0
            case opNe: sp -= 1; stack[sp - 1] = stack[sp - 1] != stack[sp] ? 1 : 0
            case opLoad: stack[sp - 1] = mem[Int(stack[sp - 1])]
            case opStore: sp -= 2; mem[Int(stack[sp])] = stack[sp + 1]
            case opBr: pc = Int(arg)
            case opBrIf: sp -= 1; if stack[sp] != 0 { pc = Int(arg) }
            case opCall:
                let c = Int(arg)
                let npar = fnNparams[c]
                let nloc = fnNlocals[c]
                framePC[fp] = pc
                frameBase[fp] = base
                fp += 1
                let newBase = base + 8
                var k = npar - 1
                while k >= 0 { sp -= 1; localsMem[newBase + k] = stack[sp]; k -= 1 }
                k = npar
                while k < nloc { localsMem[newBase + k] = 0; k += 1 }
                base = newBase
                pc = fnStart[c]
            case opReturn:
                if fp == 0 {
                    result = stack[sp - 1]
                    running = false
                } else {
                    fp -= 1
                    pc = framePC[fp]
                    base = frameBase[fp]
                }
            default:
                running = false
            }
        }
        print(steps)
        print(result)
    }
}
Main.main()
