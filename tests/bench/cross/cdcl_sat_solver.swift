func litVar(_ lit: Int64) -> Int { return Int(lit >> 1) }
func litNeg(_ lit: Int64) -> Int64 { return lit ^ 1 }
func litVal(_ assign: [Int64], _ lit: Int64) -> Int64 {
    let v = assign[Int(lit >> 1)]
    if v == -1 { return -1 }
    return ((lit & 1) == 0) ? v : (1 - v)
}
func linkWatch(_ wHead: inout [Int], _ wNext: inout [Int], _ slot: Int, _ lit: Int64) {
    let lu = Int(lit)
    wNext[slot] = wHead[lu]
    wHead[lu] = slot
}

func solveCNF(_ nVars: Int, _ origLits: [Int64], _ origOff: [Int], _ origLen: [Int], _ nOrig: Int) -> Int64 {
    let maxClauses = 8192, maxLits = 65536
    var cOff = [Int](repeating: 0, count: maxClauses)
    var cLen = [Int](repeating: 0, count: maxClauses)
    var cW0 = [Int](repeating: 0, count: maxClauses)
    var cW1 = [Int](repeating: 0, count: maxClauses)
    var lits = [Int64](repeating: 0, count: maxLits)
    var wHead = [Int](repeating: -1, count: nVars * 2)
    var wNext = [Int](repeating: -1, count: maxClauses * 2)

    var nClauses = 0, litTop = 0
    for ci in 0..<nOrig {
        let cl = origLen[ci], co = origOff[ci]
        cOff[ci] = litTop; cLen[ci] = cl
        for k in 0..<cl { lits[litTop + k] = origLits[co + k] }
        litTop += cl
        if cl >= 2 {
            cW0[ci] = 0; cW1[ci] = 1
            linkWatch(&wHead, &wNext, ci * 2, litNeg(lits[cOff[ci]]))
            linkWatch(&wHead, &wNext, ci * 2 + 1, litNeg(lits[cOff[ci] + 1]))
        }
        nClauses += 1
    }

    var assign = [Int64](repeating: -1, count: nVars)
    var level = [Int](repeating: 0, count: nVars)
    var reason = [Int](repeating: -1, count: nVars)
    var act = [Int64](repeating: 0, count: nVars)
    var seen = [Int](repeating: 0, count: nVars)
    var trail = [Int64](repeating: 0, count: nVars)
    var trailLim = [Int](repeating: 0, count: nVars)
    for i in 0..<litTop { act[litVar(lits[i])] += 1 }
    var learnt = [Int64](repeating: 0, count: nVars + 4)

    var trailSz = 0, qhead = 0, curLvl = 0
    var conflicts: Int64 = 0, actInc: Int64 = 16

    for ci in 0..<nOrig {
        if cLen[ci] == 1 {
            let lit = lits[cOff[ci]]
            let v = litVar(lit)
            let want = 1 - (lit & 1)
            if assign[v] == -1 {
                assign[v] = want; level[v] = 0; reason[v] = ci; trail[trailSz] = lit; trailSz += 1
            } else if assign[v] != want {
                return -(conflicts + 1)
            }
        }
    }

    while true {
        var confl = -1
        while qhead < trailSz && confl == -1 {
            let pLit = trail[qhead]; qhead += 1
            var slot = wHead[Int(pLit)]
            wHead[Int(pLit)] = -1
            while slot != -1 {
                let nxtSlot = wNext[slot]
                let c = slot >> 1, which = slot & 1, off = cOff[c], cl = cLen[c]
                let i0 = cW0[c], i1 = cW1[c]
                let otherIdx = (which == 0) ? i1 : i0
                let falseIdx = (which == 0) ? i0 : i1
                let first = lits[off + otherIdx]
                if litVal(assign, first) == 1 {
                    linkWatch(&wHead, &wNext, slot, pLit)
                } else {
                    var found = -1
                    for k in 0..<cl {
                        if k != otherIdx && k != falseIdx && litVal(assign, lits[off + k]) != 0 { found = k; break }
                    }
                    if found != -1 {
                        if which == 0 { cW0[c] = found } else { cW1[c] = found }
                        linkWatch(&wHead, &wNext, slot, litNeg(lits[off + found]))
                    } else {
                        linkWatch(&wHead, &wNext, slot, pLit)
                        if litVal(assign, first) == 0 {
                            confl = c
                            var rem = nxtSlot
                            while rem != -1 { let rn = wNext[rem]; linkWatch(&wHead, &wNext, rem, pLit); rem = rn }
                            break
                        } else {
                            let v = litVar(first)
                            assign[v] = 1 - (first & 1); level[v] = curLvl; reason[v] = c; trail[trailSz] = first; trailSz += 1
                        }
                    }
                }
                slot = nxtSlot
            }
        }
        if confl != -1 {
            conflicts += 1
            if curLvl == 0 { return -(conflicts + 1) }
            for i in 0..<nVars { seen[i] = 0 }
            var lLen = 1, counter = 0, cCur = confl, ti = trailSz - 1
            var pLit: Int64 = -1
            while true {
                let off = cOff[cCur], cl = cLen[cCur]
                for k in 0..<cl {
                    let ql = lits[off + k]
                    let qv = litVar(ql)
                    if seen[qv] == 0 && level[qv] > 0 && (pLit == -1 || qv != litVar(pLit)) {
                        seen[qv] = 1; act[qv] += actInc
                        if level[qv] == curLvl { counter += 1 } else { learnt[lLen] = ql; lLen += 1 }
                    }
                }
                while seen[litVar(trail[ti])] == 0 { ti -= 1 }
                pLit = trail[ti]
                if ti > 0 { ti -= 1 }
                let pv = litVar(pLit)
                seen[pv] = 0; counter -= 1
                if counter <= 0 { break }
                cCur = reason[pv]
            }
            learnt[0] = litNeg(pLit)
            var btLvl = 0, btIdx = 1
            if lLen > 1 {
                for k in 1..<lLen {
                    let lv = level[litVar(learnt[k])]
                    if lv > btLvl { btLvl = lv; btIdx = k }
                }
                learnt.swapAt(1, btIdx)
            }
            while trailSz > trailLim[btLvl] {
                trailSz -= 1
                let tv = litVar(trail[trailSz])
                assign[tv] = -1; reason[tv] = -1
            }
            curLvl = btLvl; qhead = trailSz
            var nc = -1
            if nClauses < maxClauses && litTop + lLen <= maxLits {
                nc = nClauses; nClauses += 1
                cOff[nc] = litTop; cLen[nc] = lLen
                for k in 0..<lLen { lits[litTop + k] = learnt[k] }
                litTop += lLen
                if lLen >= 2 {
                    cW0[nc] = 0; cW1[nc] = 1
                    linkWatch(&wHead, &wNext, nc * 2, litNeg(lits[cOff[nc]]))
                    linkWatch(&wHead, &wNext, nc * 2 + 1, litNeg(lits[cOff[nc] + 1]))
                }
            }
            let aLit = learnt[0], av = litVar(aLit)
            assign[av] = 1 - (aLit & 1); level[av] = curLvl; reason[av] = nc; trail[trailSz] = aLit; trailSz += 1
            actInc += 2
            if actInc > 4096 { for i in 0..<nVars { act[i] >>= 2 }; actInc >>= 2 }
        } else {
            var bestV = -1; var bestA: Int64 = -1
            for i in 0..<nVars { if assign[i] == -1 && act[i] > bestA { bestA = act[i]; bestV = i } }
            if bestV == -1 {
                for ci in 0..<nOrig {
                    let co = origOff[ci], cl = origLen[ci]
                    var satC = false
                    for k in 0..<cl { if litVal(assign, origLits[co + k]) == 1 { satC = true; break } }
                    if !satC { return -999999 }
                }
                var mHash: Int64 = 0
                for i in 0..<nVars { mHash = (mHash * 3 + assign[i] + 1) & 65535 }
                return conflicts * 65536 + mHash
            }
            trailLim[curLvl] = trailSz; curLvl += 1
            let dLit = Int64(bestV * 2 + (bestV & 1))
            assign[bestV] = 1 - (dLit & 1); level[bestV] = curLvl; reason[bestV] = -1; trail[trailSz] = dLit; trailSz += 1
        }
    }
}

func run() {
    let modV: Int64 = 1000000007
    var origLits = [Int64](repeating: 0, count: 4096)
    var origOff = [Int](repeating: 0, count: 1024)
    var origLen = [Int](repeating: 0, count: 1024)
    var rng: Int64 = 42424242, satCount: Int64 = 0, ck: Int64 = 0

    for inst in 0..<480 {
        var nVars = 0, nCl = 0, lpos = 0
        if (inst % 3) == 0 {
            let nv = 12; nVars = nv * 3
            for v in 0..<nv {
                origOff[nCl] = lpos; origLen[nCl] = 3
                origLits[lpos] = Int64((v * 3) * 2); origLits[lpos + 1] = Int64((v * 3 + 1) * 2); origLits[lpos + 2] = Int64((v * 3 + 2) * 2)
                lpos += 3; nCl += 1
            }
            let nEdges = 30 + (inst % 14)
            for _ in 0..<nEdges {
                rng = (rng * 1103515245 + 12345) & 2147483647; let u = Int(rng % Int64(nv))
                rng = (rng * 1103515245 + 12345) & 2147483647; var w = Int(rng % Int64(nv))
                if w == u { w = (w + 1) % nv }
                for c in 0..<3 {
                    origOff[nCl] = lpos; origLen[nCl] = 2
                    origLits[lpos] = Int64((u * 3 + c) * 2 + 1); origLits[lpos + 1] = Int64((w * 3 + c) * 2 + 1)
                    lpos += 2; nCl += 1
                }
            }
        } else {
            nVars = 40
            let mCl = 172 + (inst % 25)
            for _ in 0..<mCl {
                rng = (rng * 1103515245 + 12345) & 2147483647; let v0 = Int(rng % Int64(nVars))
                rng = (rng * 1103515245 + 12345) & 2147483647; var v1 = Int(rng % Int64(nVars))
                if v1 == v0 { v1 = (v1 + 1) % nVars }
                rng = (rng * 1103515245 + 12345) & 2147483647; var v2 = Int(rng % Int64(nVars))
                while v2 == v0 || v2 == v1 { v2 = (v2 + 1) % nVars }
                rng = (rng * 1103515245 + 12345) & 2147483647
                let s0 = (rng >> 4) & 1, s1 = (rng >> 5) & 1, s2 = (rng >> 6) & 1
                origOff[nCl] = lpos; origLen[nCl] = 3
                origLits[lpos] = Int64(v0 * 2) + s0; origLits[lpos + 1] = Int64(v1 * 2) + s1; origLits[lpos + 2] = Int64(v2 * 2) + s2
                lpos += 3; nCl += 1
            }
        }
        let res = solveCNF(nVars, origLits, origOff, origLen, nCl)
        if res == -999999 { return }
        if res >= 0 { satCount += 1; ck = (ck * 31 + res) % modV } else { ck = (ck * 31 - res) % modV }
    }
    print("\(satCount)\n\(ck)")
}

run()
