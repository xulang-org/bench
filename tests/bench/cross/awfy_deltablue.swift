class DBState {
    var vVal = [Int64](repeating: 0, count: 512), vDet = [Int](repeating: -1, count: 512)
    var vMark = [Int64](repeating: 0, count: 512), vWalk = [Int64](repeating: 6, count: 512)
    var vStay = [Int64](repeating: 1, count: 512), vCHead = [Int](repeating: -1, count: 512), vCnt = 0
    var cKind = [Int64](repeating: 0, count: 1024), cStr = [Int64](repeating: 0, count: 1024)
    var cDir = [Int64](repeating: 0, count: 1024), cSat = [Int64](repeating: 0, count: 1024)
    var cV1 = [Int](repeating: -1, count: 1024), cV2 = [Int](repeating: -1, count: 1024)
    var cScale = [Int](repeating: -1, count: 1024), cOff = [Int](repeating: -1, count: 1024), cCnt = 0
    var adjC = [Int](repeating: -1, count: 2048), adjNext = [Int](repeating: -1, count: 2048), adjCnt = 0
    var markGen: Int64 = 0

    func addVar(_ val: Int64) -> Int {
        let id = vCnt; vCnt += 1
        vVal[id] = val; vDet[id] = -1; vMark[id] = 0; vWalk[id] = 6; vStay[id] = 1; vCHead[id] = -1
        return id
    }
    func linkVC(_ v: Int, _ c: Int) {
        let idx = adjCnt; adjCnt += 1
        adjC[idx] = c; adjNext[idx] = vCHead[v]; vCHead[v] = idx
    }
    func cOut(_ c: Int) -> Int { return (cDir[c] == 1) ? cV2[c] : cV1[c] }
    func cIn(_ c: Int) -> Int { return (cDir[c] == 1) ? cV1[c] : cV2[c] }
    func cInputsKnown(_ c: Int, _ mark: Int64) -> Bool {
        let k = cKind[c]
        if k <= 1 { return true }
        let inp = cIn(c)
        if vMark[inp] != mark && vStay[inp] == 0 && vDet[inp] != -1 { return false }
        if k == 3 {
            let sc = cScale[c], of = cOff[c]
            if vMark[sc] != mark && vStay[sc] == 0 && vDet[sc] != -1 { return false }
            if vMark[of] != mark && vStay[of] == 0 && vDet[of] != -1 { return false }
        }
        return true
    }
    func chooseMethod(_ c: Int, _ mark: Int64) {
        let k = cKind[c]
        if k <= 1 {
            let v = cV2[c]
            cDir[c] = (vMark[v] != mark && cStr[c] < vWalk[v]) ? 1 : 0
            return
        }
        let v1 = cV1[c], v2 = cV2[c]
        if vMark[v1] == mark { cDir[c] = (vMark[v2] != mark && cStr[c] < vWalk[v2]) ? 1 : 0; return }
        if vMark[v2] == mark { cDir[c] = (vMark[v1] != mark && cStr[c] < vWalk[v1]) ? 2 : 0; return }
        if vWalk[v1] < vWalk[v2] { cDir[c] = (cStr[c] < vWalk[v1]) ? 2 : 0 }
        else { cDir[c] = (cStr[c] < vWalk[v2]) ? 1 : 0 }
    }
    func cExec(_ c: Int) {
        let k = cKind[c]
        if k == 2 {
            if cDir[c] == 1 { vVal[cV2[c]] = vVal[cV1[c]] } else { vVal[cV1[c]] = vVal[cV2[c]] }
        } else if k == 3 {
            let s = vVal[cScale[c]], o = vVal[cOff[c]]
            if cDir[c] == 1 { vVal[cV2[c]] = vVal[cV1[c]] * s + o }
            else { let d = (s == 0) ? 1 : s; vVal[cV1[c]] = (vVal[cV2[c]] - o) / d }
        }
    }
    func recalc(_ c: Int) {
        let k = cKind[c], outV = cOut(c)
        if k <= 1 {
            vWalk[outV] = cStr[c]; vStay[outV] = (k == 0) ? 1 : 0
            if vStay[outV] == 1 { cExec(c) }
            return
        }
        let inpV = cIn(c)
        vWalk[outV] = max(vWalk[inpV], cStr[c])
        var st = vStay[inpV]
        if k == 3 && (vStay[cScale[c]] == 0 || vStay[cOff[c]] == 0) { st = 0 }
        vStay[outV] = st
        if st == 1 { cExec(c) }
    }
    func incrementalAdd(_ cStart: Int) {
        markGen += 1
        let mark = markGen
        var overridden = cStart
        var q = [Int](repeating: 0, count: 512)
        while overridden != -1 {
            let c = overridden; overridden = -1
            chooseMethod(c, mark)
            if cDir[c] != 0 {
                let outV = cOut(c)
                vMark[outV] = mark
                overridden = vDet[outV]
                if overridden != -1 { cDir[overridden] = 0; cSat[overridden] = 0 }
                vDet[outV] = c; cSat[c] = 1
                var qLen = 1; q[0] = outV; var qi = 0
                while qi < qLen {
                    let v = q[qi]; qi += 1
                    var ai = vCHead[v]
                    while ai != -1 {
                        let dc = adjC[ai]
                        if cSat[dc] == 1 && dc != vDet[v] { recalc(dc); q[qLen] = cOut(dc); qLen += 1 }
                        ai = adjNext[ai]
                    }
                }
            }
        }
    }
    @discardableResult
    func addConstraint(_ kind: Int64, _ str: Int64, _ v1: Int, _ v2: Int, _ sc: Int, _ off: Int) -> Int {
        let id = cCnt; cCnt += 1
        cKind[id] = kind; cStr[id] = str; cDir[id] = 0; cSat[id] = 0
        cV1[id] = v1; cV2[id] = v2; cScale[id] = sc; cOff[id] = off
        if kind >= 2 { linkVC(v1, id) }
        linkVC(v2, id)
        if kind == 3 { linkVC(sc, id); linkVC(off, id) }
        incrementalAdd(id)
        return id
    }
    func makePlanAndExec(_ srcC: Int) -> Int64 {
        markGen += 1
        let mark = markGen
        var todo = [Int](repeating: 0, count: 512)
        var tLen = 1; todo[0] = srcC
        var executed: Int64 = 0, ti = 0
        while ti < tLen {
            let c = todo[ti]; ti += 1
            let outV = cOut(c)
            if vMark[outV] != mark && cInputsKnown(c, mark) {
                cExec(c); executed += 1; vMark[outV] = mark
                var ai = vCHead[outV]
                while ai != -1 {
                    let dc = adjC[ai]
                    if cSat[dc] == 1 && dc != vDet[outV] { todo[tLen] = dc; tLen += 1 }
                    ai = adjNext[ai]
                }
            }
        }
        return executed
    }
}

func run() {
    let modV: Int64 = 1000000007
    var totalExec: Int64 = 0, ck: Int64 = 0
    for rep in 0..<120 {
        let rep64 = Int64(rep)
        let db = DBState()
        let n = 100
        var vars = [Int](repeating: 0, count: n + 1)
        for i in 0...n { vars[i] = db.addVar(0) }
        for i in 0..<n { db.addConstraint(2, 0, vars[i], vars[i + 1], -1, -1) }
        db.addConstraint(0, 4, -1, vars[n], -1, -1)
        let editC = db.addConstraint(1, 1, -1, vars[0], -1, -1)
        for i in 0..<100 {
            db.vVal[vars[0]] = Int64(i) + rep64
            totalExec += db.makePlanAndExec(editC)
            ck = (ck * 31 + db.vVal[vars[n]]) % modV
        }

        let db2 = DBState()
        let scaleV = db2.addVar(10), offV = db2.addVar(1000)
        var dst = 0
        for i in 0..<n {
            let src = db2.addVar(Int64(i))
            dst = db2.addVar(Int64(i))
            db2.addConstraint(0, 4, -1, src, -1, -1)
            db2.addConstraint(3, 0, src, dst, scaleV, offV)
        }
        let editS = db2.addConstraint(1, 1, -1, scaleV, -1, -1)
        db2.vVal[scaleV] = 5 + (rep64 % 7)
        totalExec += db2.makePlanAndExec(editS)
        ck = (ck * 31 + db2.vVal[dst]) % modV

        let editO = db2.addConstraint(1, 1, -1, offV, -1, -1)
        db2.vVal[offV] = 2000 + rep64
        totalExec += db2.makePlanAndExec(editO)
        ck = (ck * 31 + db2.vVal[dst]) % modV
    }
    print("\(totalExec)\n\(ck)")
}

run()
