struct Main {
    static func rectArea(_ ax1: Int64, _ ay1: Int64, _ ax2: Int64, _ ay2: Int64) -> Int64 {
        (ax2 - ax1) * (ay2 - ay1)
    }

    static func boxDistSq(_ px: Int64, _ py: Int64, _ ax1: Int64, _ ay1: Int64, _ ax2: Int64, _ ay2: Int64) -> Int64 {
        let dx: Int64 = px < ax1 ? (ax1 - px) : (px > ax2 ? (px - ax2) : 0)
        let dy: Int64 = py < ay1 ? (ay1 - py) : (py > ay2 ? (py - ay2) : 0)
        return dx * dx + dy * dy
    }

    static func main() {
        let modV: Int64 = 1000000007
        let nBoxes = 10000
        let maxNodes = 4096

        var bx1 = [Int64](repeating: 0, count: nBoxes)
        var by1 = [Int64](repeating: 0, count: nBoxes)
        var bx2 = [Int64](repeating: 0, count: nBoxes)
        var by2 = [Int64](repeating: 0, count: nBoxes)
        var rng: Int64 = 33445566
        for i in 0..<nBoxes {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let x = rng % 100000
            rng = (rng * 1103515245 + 12345) & 2147483647
            let y = rng % 100000
            rng = (rng * 1103515245 + 12345) & 2147483647
            let w = 10 + (rng % 400)
            rng = (rng * 1103515245 + 12345) & 2147483647
            let h = 10 + (rng % 400)
            bx1[i] = x; by1[i] = y; bx2[i] = x + w; by2[i] = y + h
        }

        var isLeaf = [Int](repeating: 0, count: maxNodes)
        var count = [Int](repeating: 0, count: maxNodes)
        var parent = [Int](repeating: -1, count: maxNodes)
        var x1 = [Int64](repeating: 0, count: maxNodes)
        var y1 = [Int64](repeating: 0, count: maxNodes)
        var x2 = [Int64](repeating: 0, count: maxNodes)
        var y2 = [Int64](repeating: 0, count: maxNodes)
        var children = [Int](repeating: -1, count: maxNodes * 16)
        isLeaf[0] = 1
        var nNodes = 1
        var root = 0

        func recompute(_ node: Int) {
            let cnt = count[node]
            if cnt == 0 { return }
            let off = node * 16
            let lf = isLeaf[node] == 1
            var mx1: Int64 = 2000000000, my1: Int64 = 2000000000
            var mx2: Int64 = -2000000000, my2: Int64 = -2000000000
            for i in 0..<cnt {
                let cid = children[off + i]
                let cx1 = lf ? bx1[cid] : x1[cid]
                let cy1 = lf ? by1[cid] : y1[cid]
                let cx2 = lf ? bx2[cid] : x2[cid]
                let cy2 = lf ? by2[cid] : y2[cid]
                if cx1 < mx1 { mx1 = cx1 }
                if cy1 < my1 { my1 = cy1 }
                if cx2 > mx2 { mx2 = cx2 }
                if cy2 > my2 { my2 = cy2 }
            }
            x1[node] = mx1; y1[node] = my1; x2[node] = mx2; y2[node] = my2
        }

        var tmpC = [Int](repeating: 0, count: 17)
        var tmpX1 = [Int64](repeating: 0, count: 17)
        var tmpY1 = [Int64](repeating: 0, count: 17)
        var tmpX2 = [Int64](repeating: 0, count: 17)
        var tmpY2 = [Int64](repeating: 0, count: 17)
        var used = [Bool](repeating: false, count: 17)

        func splitNode(_ node: Int, _ extraChild: Int) -> Int {
            let lf = isLeaf[node]
            let off = node * 16
            for i in 0..<16 {
                let cid = children[off + i]
                tmpC[i] = cid
                if lf == 1 {
                    tmpX1[i] = bx1[cid]; tmpY1[i] = by1[cid]; tmpX2[i] = bx2[cid]; tmpY2[i] = by2[cid]
                } else {
                    tmpX1[i] = x1[cid]; tmpY1[i] = y1[cid]; tmpX2[i] = x2[cid]; tmpY2[i] = y2[cid]
                }
                used[i] = false
            }
            tmpC[16] = extraChild
            if lf == 1 {
                tmpX1[16] = bx1[extraChild]; tmpY1[16] = by1[extraChild]; tmpX2[16] = bx2[extraChild]; tmpY2[16] = by2[extraChild]
            } else {
                tmpX1[16] = x1[extraChild]; tmpY1[16] = y1[extraChild]; tmpX2[16] = x2[extraChild]; tmpY2[16] = y2[extraChild]
            }
            used[16] = false

            var s1 = 0, s2 = 1
            var worstWaste: Int64 = -1000000000000
            for i in 0..<17 {
                let ai = rectArea(tmpX1[i], tmpY1[i], tmpX2[i], tmpY2[i])
                for j in (i + 1)..<17 {
                    let ux1 = tmpX1[i] < tmpX1[j] ? tmpX1[i] : tmpX1[j]
                    let uy1 = tmpY1[i] < tmpY1[j] ? tmpY1[i] : tmpY1[j]
                    let ux2 = tmpX2[i] > tmpX2[j] ? tmpX2[i] : tmpX2[j]
                    let uy2 = tmpY2[i] > tmpY2[j] ? tmpY2[i] : tmpY2[j]
                    let aj = rectArea(tmpX1[j], tmpY1[j], tmpX2[j], tmpY2[j])
                    let waste = rectArea(ux1, uy1, ux2, uy2) - ai - aj
                    if waste > worstWaste { worstWaste = waste; s1 = i; s2 = j }
                }
            }

            let newNode = nNodes; nNodes += 1
            isLeaf[newNode] = lf; parent[newNode] = parent[node]
            used[s1] = true; used[s2] = true
            children[off] = tmpC[s1]; count[node] = 1
            var g1x1 = tmpX1[s1], g1y1 = tmpY1[s1], g1x2 = tmpX2[s1], g1y2 = tmpY2[s1]
            let noff = newNode * 16
            children[noff] = tmpC[s2]; count[newNode] = 1
            var g2x1 = tmpX1[s2], g2y1 = tmpY1[s2], g2x2 = tmpX2[s2], g2y2 = tmpY2[s2]
            if lf == 0 { parent[tmpC[s1]] = node; parent[tmpC[s2]] = newNode }

            var rem = 15
            while rem > 0 {
                let c1 = count[node], c2 = count[newNode]
                if c1 + rem == 4 {
                    for i in 0..<17 where !used[i] {
                        children[off + count[node]] = tmpC[i]; count[node] += 1
                        if lf == 0 { parent[tmpC[i]] = node }
                        used[i] = true
                    }
                    break
                }
                if c2 + rem == 4 {
                    for i in 0..<17 where !used[i] {
                        children[noff + count[newNode]] = tmpC[i]; count[newNode] += 1
                        if lf == 0 { parent[tmpC[i]] = newNode }
                        used[i] = true
                    }
                    break
                }
                let a1 = rectArea(g1x1, g1y1, g1x2, g1y2), a2 = rectArea(g2x1, g2y1, g2x2, g2y2)
                var bestI = -1, bestGrp = 1
                var bestDiff: Int64 = -1
                for i in 0..<17 where !used[i] {
                    let nx1 = tmpX1[i] < g1x1 ? tmpX1[i] : g1x1
                    let ny1 = tmpY1[i] < g1y1 ? tmpY1[i] : g1y1
                    let nx2 = tmpX2[i] > g1x2 ? tmpX2[i] : g1x2
                    let ny2 = tmpY2[i] > g1y2 ? tmpY2[i] : g1y2
                    let d1 = rectArea(nx1, ny1, nx2, ny2) - a1
                    let mx1 = tmpX1[i] < g2x1 ? tmpX1[i] : g2x1
                    let my1 = tmpY1[i] < g2y1 ? tmpY1[i] : g2y1
                    let mx2 = tmpX2[i] > g2x2 ? tmpX2[i] : g2x2
                    let my2 = tmpY2[i] > g2y2 ? tmpY2[i] : g2y2
                    let d2 = rectArea(mx1, my1, mx2, my2) - a2
                    let diff = abs(d1 - d2)
                    if diff > bestDiff {
                        bestDiff = diff; bestI = i
                        bestGrp = (d1 < d2 || (d1 == d2 && (a1 < a2 || (a1 == a2 && c1 <= c2)))) ? 1 : 2
                    }
                }
                used[bestI] = true; rem -= 1
                if bestGrp == 1 {
                    children[off + count[node]] = tmpC[bestI]; count[node] += 1
                    if lf == 0 { parent[tmpC[bestI]] = node }
                    if tmpX1[bestI] < g1x1 { g1x1 = tmpX1[bestI] }
                    if tmpY1[bestI] < g1y1 { g1y1 = tmpY1[bestI] }
                    if tmpX2[bestI] > g1x2 { g1x2 = tmpX2[bestI] }
                    if tmpY2[bestI] > g1y2 { g1y2 = tmpY2[bestI] }
                } else {
                    children[noff + count[newNode]] = tmpC[bestI]; count[newNode] += 1
                    if lf == 0 { parent[tmpC[bestI]] = newNode }
                    if tmpX1[bestI] < g2x1 { g2x1 = tmpX1[bestI] }
                    if tmpY1[bestI] < g2y1 { g2y1 = tmpY1[bestI] }
                    if tmpX2[bestI] > g2x2 { g2x2 = tmpX2[bestI] }
                    if tmpY2[bestI] > g2y2 { g2y2 = tmpY2[bestI] }
                }
            }
            recompute(node); recompute(newNode)
            return newNode
        }

        for bi in 0..<nBoxes {
            let rx1 = bx1[bi], ry1 = by1[bi], rx2 = bx2[bi], ry2 = by2[bi]
            var cur = root
            while isLeaf[cur] == 0 {
                let cnt = count[cur], off = cur * 16
                var bestC = children[off]
                var bestEnl: Int64 = 9000000000000000, bestArea: Int64 = 9000000000000000
                for k in 0..<cnt {
                    let ch = children[off + k]
                    let ca = rectArea(x1[ch], y1[ch], x2[ch], y2[ch])
                    let ux1 = rx1 < x1[ch] ? rx1 : x1[ch]
                    let uy1 = ry1 < y1[ch] ? ry1 : y1[ch]
                    let ux2 = rx2 > x2[ch] ? rx2 : x2[ch]
                    let uy2 = ry2 > y2[ch] ? ry2 : y2[ch]
                    let enl = rectArea(ux1, uy1, ux2, uy2) - ca
                    if enl < bestEnl || (enl == bestEnl && ca < bestArea) {
                        bestEnl = enl; bestArea = ca; bestC = ch
                    }
                }
                cur = bestC
            }
            var insNode = cur, insItem = bi
            while true {
                let cnt = count[insNode]
                if cnt < 16 {
                    children[insNode * 16 + cnt] = insItem
                    if isLeaf[insNode] == 0 { parent[insItem] = insNode }
                    count[insNode] = cnt + 1
                    recompute(insNode)
                    break
                }
                let sib = splitNode(insNode, insItem)
                let par = parent[insNode]
                if par == -1 {
                    let nr = nNodes; nNodes += 1
                    isLeaf[nr] = 0; count[nr] = 2; parent[nr] = -1
                    children[nr * 16] = insNode; children[nr * 16 + 1] = sib
                    parent[insNode] = nr; parent[sib] = nr
                    recompute(nr); root = nr
                    break
                }
                recompute(par)
                insNode = par; insItem = sib
            }
            var anc = parent[cur]
            while anc != -1 {
                recompute(anc)
                anc = parent[anc]
            }
        }

        var stk = [Int](repeating: 0, count: 2048)
        var totalHits: Int64 = 0, ck: Int64 = 0
        for _ in 0..<6000 {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let qx1 = rng % 99000
            rng = (rng * 1103515245 + 12345) & 2147483647
            let qy1 = rng % 99000
            let qx2 = qx1 + 1200 + ((rng >> 8) % 800)
            let qy2 = qy1 + 1200 + ((rng >> 12) % 800)
            var sp = 1; stk[0] = root
            var hits: Int64 = 0, h: Int64 = 0
            while sp > 0 {
                sp -= 1
                let nd = stk[sp], cnt = count[nd], off = nd * 16
                if isLeaf[nd] == 1 {
                    for k in 0..<cnt {
                        let cid = children[off + k]
                        if bx1[cid] <= qx2 && bx2[cid] >= qx1 && by1[cid] <= qy2 && by2[cid] >= qy1 {
                            hits += 1; h = (h + Int64(cid) + 1) % modV
                        }
                    }
                } else {
                    for k in 0..<cnt {
                        let ch = children[off + k]
                        if x1[ch] <= qx2 && x2[ch] >= qx1 && y1[ch] <= qy2 && y2[ch] >= qy1 {
                            stk[sp] = ch; sp += 1
                        }
                    }
                }
            }
            totalHits += hits
            ck = (ck * 31 + hits * 13 + h) % modV
        }

        var pqD = [Int64](repeating: 0, count: 4096)
        var pqID = [Int](repeating: 0, count: 4096)
        var pqLeaf = [Int](repeating: 0, count: 4096)
        for _ in 0..<3000 {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let px = rng % 100000
            rng = (rng * 1103515245 + 12345) & 2147483647
            let py = rng % 100000
            var hsz = 1, foundK = 0
            pqD[0] = boxDistSq(px, py, x1[root], y1[root], x2[root], y2[root])
            pqID[0] = root; pqLeaf[0] = 0
            while hsz > 0 && foundK < 4 {
                let cd = pqD[0], cid = pqID[0], citem = pqLeaf[0]
                hsz -= 1
                if hsz > 0 {
                    pqD[0] = pqD[hsz]; pqID[0] = pqID[hsz]; pqLeaf[0] = pqLeaf[hsz]
                    var p = 0
                    while true {
                        let lch = p * 2 + 1
                        if lch >= hsz { break }
                        var sm = lch; let rch = lch + 1
                        if rch < hsz && (pqD[rch] < pqD[lch] || (pqD[rch] == pqD[lch] && (pqLeaf[rch] > pqLeaf[lch] || (pqLeaf[rch] == pqLeaf[lch] && pqID[rch] < pqID[lch])))) {
                            sm = rch
                        }
                        if pqD[p] < pqD[sm] || (pqD[p] == pqD[sm] && (pqLeaf[p] > pqLeaf[sm] || (pqLeaf[p] == pqLeaf[sm] && pqID[p] <= pqID[sm]))) {
                            break
                        }
                        pqD.swapAt(p, sm); pqID.swapAt(p, sm); pqLeaf.swapAt(p, sm)
                        p = sm
                    }
                }
                if citem == 1 {
                    foundK += 1; totalHits += 1
                    ck = (ck * 31 + Int64(cid) + (cd & 65535)) % modV
                } else {
                    let cnt = count[cid], off = cid * 16, lf = isLeaf[cid]
                    for k in 0..<cnt {
                        let ch = children[off + k]
                        let nd = lf == 1 ? boxDistSq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
                                         : boxDistSq(px, py, x1[ch], y1[ch], x2[ch], y2[ch])
                        var cp = hsz
                        pqD[cp] = nd; pqID[cp] = ch; pqLeaf[cp] = lf
                        hsz += 1
                        while cp > 0 {
                            let par = (cp - 1) / 2
                            if pqD[par] < pqD[cp] || (pqD[par] == pqD[cp] && (pqLeaf[par] > pqLeaf[cp] || (pqLeaf[par] == pqLeaf[cp] && pqID[par] <= pqID[cp]))) {
                                break
                            }
                            pqD.swapAt(par, cp); pqID.swapAt(par, cp); pqLeaf.swapAt(par, cp)
                            cp = par
                        }
                    }
                }
            }
        }
        print(totalHits)
        print(ck)
    }
}
Main.main()
