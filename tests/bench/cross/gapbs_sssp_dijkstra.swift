func run() {
    let modV: Int64 = 1000000007
    let n = 8192, m = 65536
    let infD: Int64 = 1000000000000

    var uArr = [Int](repeating: 0, count: m)
    var vArr = [Int](repeating: 0, count: m)
    var wArr = [Int64](repeating: 0, count: m)
    var deg = [Int](repeating: 0, count: n)

    var rng: Int64 = 55667788
    for i in 0..<m {
        rng = (rng * 1103515245 + 12345) & 2147483647
        let u = Int((rng >> 8) & 8191)
        rng = (rng * 1103515245 + 12345) & 2147483647
        var v = Int((rng >> 8) & 8191)
        if v == u { v = (v + 1) & 8191 }
        rng = (rng * 1103515245 + 12345) & 2147483647
        uArr[i] = u; vArr[i] = v; wArr[i] = 1 + ((rng >> 8) & 255)
        deg[u] += 1
    }

    var rowPtr = [Int](repeating: 0, count: n + 1)
    var curPos = [Int](repeating: 0, count: n)
    var accP = 0
    for i in 0..<n { curPos[i] = accP; accP += deg[i]; rowPtr[i + 1] = accP }
    var colIdx = [Int](repeating: 0, count: m)
    var colW = [Int64](repeating: 0, count: m)
    for i in 0..<m {
        let u = uArr[i]
        let p = curPos[u]
        colIdx[p] = vArr[i]; colW[p] = wArr[i]
        curPos[u] = p + 1
    }

    var dist = [Int64](repeating: infD, count: n)
    var heapD = [Int64](repeating: 0, count: m + n)
    var heapV = [Int](repeating: 0, count: m + n)
    var totalSettled: Int64 = 0
    var ck: Int64 = 0

    for sIdx in 0..<16 {
        let src = (sIdx * 509 + 17) & 8191
        for i in 0..<n { dist[i] = infD }
        dist[src] = 0
        var hsize = 1
        heapD[0] = 0; heapV[0] = src

        while hsize > 0 {
            let d = heapD[0]
            let u = heapV[0]
            hsize -= 1
            if hsize > 0 {
                heapD[0] = heapD[hsize]
                heapV[0] = heapV[hsize]
                var p = 0
                while true {
                    let lch = p * 2 + 1
                    if lch >= hsize { break }
                    var sm = lch
                    let rch = lch + 1
                    if rch < hsize && (heapD[rch] < heapD[lch] || (heapD[rch] == heapD[lch] && heapV[rch] < heapV[lch])) { sm = rch }
                    if heapD[p] < heapD[sm] || (heapD[p] == heapD[sm] && heapV[p] <= heapV[sm]) { break }
                    heapD.swapAt(p, sm)
                    heapV.swapAt(p, sm)
                    p = sm
                }
            }
            if d == dist[u] {
                totalSettled += 1
                for e in rowPtr[u]..<rowPtr[u + 1] {
                    let v = colIdx[e]
                    let nd = d + colW[e]
                    if nd < dist[v] {
                        dist[v] = nd
                        var cp = hsize
                        heapD[cp] = nd; heapV[cp] = v
                        hsize += 1
                        while cp > 0 {
                            let par = (cp - 1) / 2
                            if heapD[par] < heapD[cp] || (heapD[par] == heapD[cp] && heapV[par] <= heapV[cp]) { break }
                            heapD.swapAt(par, cp)
                            heapV.swapAt(par, cp)
                            cp = par
                        }
                    }
                }
            }
        }
        var h: Int64 = 0
        for d in dist where d < infD { h = (h * 131 + d) % modV }
        ck = (ck * 31 + h) % modV
    }
    print("\(totalSettled)\n\(ck)")
}

run()
