func l2Sq(_ vecs: [Int64], _ dim: Int, _ a: Int, _ b: Int) -> Int64 {
    var s: Int64 = 0
    let oa = a * dim
    let ob = b * dim
    for k in 0..<dim {
        let d = vecs[oa + k] - vecs[ob + k]
        s += d * d
    }
    return s
}

func l2SqQ(_ vecs: [Int64], _ q: [Int64], _ qOff: Int, _ dim: Int, _ a: Int) -> Int64 {
    var s: Int64 = 0
    let oa = a * dim
    for k in 0..<dim {
        let d = vecs[oa + k] - q[qOff + k]
        s += d * d
    }
    return s
}

func searchLayer(
    _ vecs: [Int64], _ dim: Int, _ q: [Int64], _ qOff: Int, _ isVecQ: Bool, _ qNode: Int,
    _ entry: Int, _ lvl: Int, _ ef: Int, _ adjDeg: [Int64], _ adjList: [Int64],
    _ m0: Int, _ mMax: Int, _ vis: inout [Int64], _ visGen: Int64,
    _ candID: inout [Int], _ candDist: inout [Int64], _ resID: inout [Int], _ resDist: inout [Int64]
) -> (Int, Int64) {
    let d0 = isVecQ ? l2SqQ(vecs, q, qOff, dim, entry) : l2Sq(vecs, dim, entry, qNode)
    vis[entry] = visGen
    var candN = 1
    candID[0] = entry
    candDist[0] = d0
    var resN = 1
    resID[0] = entry
    resDist[0] = d0
    var hops: Int64 = 0

    while candN > 0 {
        let curID = candID[0]
        let curD = candDist[0]
        candN -= 1
        if candN > 0 {
            candID[0] = candID[candN]
            candDist[0] = candDist[candN]
            var p = 0
            while true {
                let lch = p * 2 + 1
                if lch >= candN { break }
                var sm = lch
                let rch = lch + 1
                if rch < candN {
                    if candDist[rch] < candDist[lch] || (candDist[rch] == candDist[lch] && candID[rch] < candID[lch]) {
                        sm = rch
                    }
                }
                if candDist[p] < candDist[sm] || (candDist[p] == candDist[sm] && candID[p] <= candID[sm]) { break }
                candID.swapAt(p, sm)
                candDist.swapAt(p, sm)
                p = sm
            }
        }

        var worstD = resDist[resN - 1]
        var worstID = resID[resN - 1]
        if resN >= ef && (curD > worstD || (curD == worstD && curID > worstID)) { break }

        let slotOff = (lvl == 0) ? (curID * m0) : (2048 * m0 + ((lvl - 1) * 2048 + curID) * mMax)
        let deg = Int(adjDeg[lvl * 2048 + curID])
        for k in 0..<deg {
            let nb = Int(adjList[slotOff + k])
            if vis[nb] != visGen {
                vis[nb] = visGen
                hops += 1
                let nd = isVecQ ? l2SqQ(vecs, q, qOff, dim, nb) : l2Sq(vecs, dim, nb, qNode)
                worstD = resDist[resN - 1]
                worstID = resID[resN - 1]
                if resN < ef || nd < worstD || (nd == worstD && nb < worstID) {
                    var cp = candN
                    candID[cp] = nb
                    candDist[cp] = nd
                    candN += 1
                    while cp > 0 {
                        let par = (cp - 1) / 2
                        if candDist[par] < candDist[cp] || (candDist[par] == candDist[cp] && candID[par] <= candID[cp]) { break }
                        candID.swapAt(par, cp)
                        candDist.swapAt(par, cp)
                        cp = par
                    }
                    var pos = resN
                    if resN < ef { resN += 1 } else { pos = resN - 1 }
                    while pos > 0 {
                        let pd = resDist[pos - 1]
                        let pi = resID[pos - 1]
                        if nd < pd || (nd == pd && nb < pi) {
                            resDist[pos] = pd
                            resID[pos] = pi
                            pos -= 1
                        } else {
                            break
                        }
                    }
                    resDist[pos] = nd
                    resID[pos] = nb
                }
            }
        }
    }
    return (resN, hops)
}

func run() {
    let modV: Int64 = 1000000007
    let nNodes = 2048, dim = 16, mMax = 8, m0 = 16, efConst = 16, efSearch = 24, nLevels = 4, nQueries = 1600
    var rng: Int64 = 31415926

    var vecs = [Int64](repeating: 0, count: nNodes * dim)
    for i in 0..<vecs.count {
        rng = (rng * 1103515245 + 12345) & 2147483647
        vecs[i] = (rng & 255) - 128
    }
    var nodeLvl = [Int](repeating: 0, count: nNodes)
    for i in 0..<nNodes {
        rng = (rng * 1103515245 + 12345) & 2147483647
        let r = (rng >> 8) & 63
        nodeLvl[i] = (r == 0) ? 3 : (r <= 3) ? 2 : (r <= 15) ? 1 : 0
    }

    var adjDeg = [Int64](repeating: 0, count: nLevels * nNodes)
    var adjList = [Int64](repeating: 0, count: nNodes * m0 + 3 * nNodes * mMax)
    var vis = [Int64](repeating: 0, count: nNodes)
    var visGen: Int64 = 0
    var candID = [Int](repeating: 0, count: nNodes)
    var candDist = [Int64](repeating: 0, count: nNodes)
    var resID = [Int](repeating: 0, count: nNodes)
    var resDist = [Int64](repeating: 0, count: nNodes)
    let dummyQ = [Int64](repeating: 0, count: dim)

    var entry = 0
    var maxLvl = nodeLvl[0]
    var totalHops: Int64 = 0

    for u in 1..<nNodes {
        let ulvl = nodeLvl[u]
        var cur = entry
        var curD = l2Sq(vecs, dim, cur, u)
        if maxLvl > ulvl {
            var lv = maxLvl
            while lv > ulvl {
                var changed = true
                while changed {
                    changed = false
                    let slotOff = nNodes * m0 + ((lv - 1) * nNodes + cur) * mMax
                    let deg = Int(adjDeg[lv * nNodes + cur])
                    for k in 0..<deg {
                        let nb = Int(adjList[slotOff + k])
                        totalHops += 1
                        let nd = l2Sq(vecs, dim, nb, u)
                        if nd < curD || (nd == curD && nb < cur) {
                            curD = nd; cur = nb; changed = true
                        }
                    }
                }
                lv -= 1
            }
        }
        let topL = min(ulvl, maxLvl)
        var lv = topL
        while lv >= 0 {
            visGen += 1
            let (resN, hops) = searchLayer(
                vecs, dim, dummyQ, 0, false, u, cur, lv, efConst,
                adjDeg, adjList, m0, mMax, &vis, visGen,
                &candID, &candDist, &resID, &resDist
            )
            totalHops += hops
            let mLim = (lv == 0) ? m0 : mMax
            let take = min(resN, mLim)
            let uOff = (lv == 0) ? (u * m0) : (nNodes * m0 + ((lv - 1) * nNodes + u) * mMax)
            for k in 0..<take {
                let nb = resID[k]
                adjList[uOff + k] = Int64(nb)
                adjDeg[lv * nNodes + u] = Int64(k + 1)
                let nbOff = (lv == 0) ? (nb * m0) : (nNodes * m0 + ((lv - 1) * nNodes + nb) * mMax)
                let nbDeg = Int(adjDeg[lv * nNodes + nb])
                if nbDeg < mLim {
                    adjList[nbOff + nbDeg] = Int64(u)
                    adjDeg[lv * nNodes + nb] = Int64(nbDeg + 1)
                } else {
                    let du = l2Sq(vecs, dim, nb, u)
                    var worstIdx = -1
                    var worstVal = du
                    for j in 0..<nbDeg {
                        let dj = l2Sq(vecs, dim, nb, Int(adjList[nbOff + j]))
                        if dj > worstVal { worstVal = dj; worstIdx = j }
                    }
                    if worstIdx >= 0 { adjList[nbOff + worstIdx] = Int64(u) }
                }
            }
            if resN > 0 { cur = resID[0] }
            lv -= 1
        }
        if ulvl > maxLvl { maxLvl = ulvl; entry = u }
    }

    var queries = [Int64](repeating: 0, count: nQueries * dim)
    for i in 0..<queries.count {
        rng = (rng * 1103515245 + 12345) & 2147483647
        queries[i] = (rng & 255) - 128
    }

    var ck: Int64 = 0
    for qi in 0..<nQueries {
        let qOff = qi * dim
        var cur = entry
        var curD = l2SqQ(vecs, queries, qOff, dim, cur)
        if maxLvl > 0 {
            var lv = maxLvl
            while lv > 0 {
                var changed = true
                while changed {
                    changed = false
                    let slotOff = nNodes * m0 + ((lv - 1) * nNodes + cur) * mMax
                    let deg = Int(adjDeg[lv * nNodes + cur])
                    for k in 0..<deg {
                        let nb = Int(adjList[slotOff + k])
                        totalHops += 1
                        let nd = l2SqQ(vecs, queries, qOff, dim, nb)
                        if nd < curD || (nd == curD && nb < cur) {
                            curD = nd; cur = nb; changed = true
                        }
                    }
                }
                lv -= 1
            }
        }
        visGen += 1
        let (resN, hops) = searchLayer(
            vecs, dim, queries, qOff, true, 0, cur, 0, efSearch,
            adjDeg, adjList, m0, mMax, &vis, visGen,
            &candID, &candDist, &resID, &resDist
        )
        totalHops += hops
        let topK = min(resN, 8)
        var h: Int64 = 0
        for k in 0..<topK {
            h = (h * 131 + Int64(resID[k]) * 17 + (resDist[k] & 65535)) % modV
        }
        ck = (ck * 31 + h) % modV
    }
    print("\(totalHops)\n\(ck)")
}

run()
