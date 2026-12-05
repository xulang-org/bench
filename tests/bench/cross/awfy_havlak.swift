class HavlakCFG {
    var outHead = [Int](repeating: -1, count: 2048), outTo = [Int](repeating: 0, count: 8192), outNext = [Int](repeating: -1, count: 8192), outCnt = 0
    var inHead = [Int](repeating: -1, count: 2048), inFrom = [Int](repeating: 0, count: 8192), inNext = [Int](repeating: -1, count: 8192), inCnt = 0
    var nNodes = 0

    func addEdge(_ u: Int, _ v: Int) {
        let oe = outCnt; outCnt += 1
        outTo[oe] = v; outNext[oe] = outHead[u]; outHead[u] = oe
        let ie = inCnt; inCnt += 1
        inFrom[ie] = u; inNext[ie] = inHead[v]; inHead[v] = ie
        if u + 1 > nNodes { nNodes = u + 1 }
        if v + 1 > nNodes { nNodes = v + 1 }
    }
    func buildDiamond(_ s: Int) -> Int {
        addEdge(s, s + 1); addEdge(s, s + 2); addEdge(s + 1, s + 3); addEdge(s + 2, s + 3)
        return s + 3
    }
    func buildStraight(_ s: Int, _ n: Int) -> Int {
        for i in 0..<n { addEdge(s + i, s + i + 1) }
        return s + n
    }
    func buildBaseLoop(_ fromN: Int) -> Int {
        let header = buildStraight(fromN, 1)
        let d1 = buildDiamond(header)
        let d11 = buildStraight(d1, 1)
        let d2 = buildDiamond(d11)
        let footer = buildStraight(d2, 1)
        addEdge(d2, d11); addEdge(d1, header); addEdge(footer, fromN)
        return buildStraight(footer, 1)
    }
}

func ufFind(_ uf: inout [Int], _ x: Int) -> Int {
    var r = x
    while uf[r] != r { r = uf[r] }
    var c = x
    while c != r { let nx = uf[c]; uf[c] = r; c = nx }
    return r
}

func run() {
    let modV: Int64 = 1000000007
    let maxE = 8192
    let cfg = HavlakCFG()
    cfg.addEdge(0, 2)
    for _ in 0..<8 {
        var cur = 2
        for _ in 0..<6 { cur = cfg.buildBaseLoop(cur) }
        let ns = cfg.nNodes
        cfg.addEdge(cur, ns)
        let d = cfg.buildDiamond(ns)
        cfg.addEdge(d, 3)
    }
    cfg.addEdge(cfg.nNodes - 1, 1)

    let n = cfg.nNodes
    var number = [Int](repeating: -1, count: n)
    var nodesByDFS = [Int](repeating: 0, count: n)
    var lastDFS = [Int](repeating: -1, count: n)
    var header = [Int](repeating: 0, count: n)
    var nodeType = [Int](repeating: 1, count: n)
    var uf = [Int](repeating: 0, count: n)
    var dfsStkNode = [Int](repeating: 0, count: n)
    var dfsStkEdge = [Int](repeating: -1, count: n)
    var work = [Int](repeating: 0, count: n)
    var poolMark = [Int](repeating: 0, count: n)
    var bpHead = [Int](repeating: -1, count: n)
    var nbpHead = [Int](repeating: -1, count: n)
    var bpVal = [Int](repeating: 0, count: maxE)
    var bpNext = [Int](repeating: -1, count: maxE)
    var nbpVal = [Int](repeating: 0, count: maxE)
    var nbpNext = [Int](repeating: -1, count: maxE)

    var totalLoops: Int64 = 0, ck: Int64 = 0
    for _ in 0..<500 {
        for i in 0..<n {
            number[i] = -1; lastDFS[i] = -1; header[i] = 0; nodeType[i] = 1; uf[i] = i
            bpHead[i] = -1; nbpHead[i] = -1; poolMark[i] = 0
        }
        nodeType[0] = 0; number[0] = 0; nodesByDFS[0] = 0
        var dfsCnt = 1, sp = 1
        dfsStkNode[0] = 0; dfsStkEdge[0] = cfg.outHead[0]
        while sp > 0 {
            let u = dfsStkNode[sp - 1], e = dfsStkEdge[sp - 1]
            if e != -1 {
                dfsStkEdge[sp - 1] = cfg.outNext[e]
                let v = cfg.outTo[e]
                if number[v] == -1 {
                    number[v] = dfsCnt; nodesByDFS[dfsCnt] = v; dfsCnt += 1
                    dfsStkNode[sp] = v; dfsStkEdge[sp] = cfg.outHead[v]; sp += 1
                }
            } else {
                lastDFS[u] = dfsCnt - 1; sp -= 1
            }
        }

        var bpCnt = 0, nbpCnt = 0
        for wDFS in 0..<dfsCnt {
            let w = nodesByDFS[wDFS]
            var ie = cfg.inHead[w]
            while ie != -1 {
                let v = cfg.inFrom[ie]
                if number[v] != -1 {
                    let vn = number[v]
                    if wDFS <= vn && vn <= lastDFS[w] {
                        bpVal[bpCnt] = vn; bpNext[bpCnt] = bpHead[wDFS]; bpHead[wDFS] = bpCnt; bpCnt += 1
                    } else {
                        nbpVal[nbpCnt] = vn; nbpNext[nbpCnt] = nbpHead[wDFS]; nbpHead[wDFS] = nbpCnt; nbpCnt += 1
                    }
                }
                ie = cfg.inNext[ie]
            }
        }

        var loopsFound: Int64 = 0
        var markGen = 0
        var wDFS = dfsCnt - 1
        while wDFS >= 0 {
            var nodePoolCnt = 0, be = bpHead[wDFS]
            while be != -1 {
                let vDFS = bpVal[be]
                if vDFS != wDFS { markGen += 1; work[nodePoolCnt] = ufFind(&uf, vDFS); nodePoolCnt += 1 }
                else { nodeType[wDFS] = 3 }
                be = bpNext[be]
            }
            if nodePoolCnt > 0 {
                markGen += 1
                var wlLen = 0
                for pi in 0..<nodePoolCnt {
                    let nd = work[pi]
                    if poolMark[nd] != markGen { poolMark[nd] = markGen; work[wlLen] = nd; wlLen += 1 }
                }
                nodeType[wDFS] = 2
                var wi = 0
                while wi < wlLen {
                    let x = work[wi]; wi += 1
                    var ne = nbpHead[x]
                    while ne != -1 {
                        let y = ufFind(&uf, nbpVal[ne])
                        if y < wDFS || y > lastDFS[wDFS] { nodeType[wDFS] = 4 }
                        else if y != wDFS && poolMark[y] != markGen { poolMark[y] = markGen; work[wlLen] = y; wlLen += 1 }
                        ne = nbpNext[ne]
                    }
                }
                for pi in 0..<wlLen { let nd = work[pi]; header[nd] = wDFS; uf[nd] = wDFS }
                loopsFound += 1
            } else if nodeType[wDFS] == 3 {
                loopsFound += 1
            }
            wDFS -= 1
        }
        totalLoops += loopsFound
        var h = loopsFound
        for i in 0..<dfsCnt { h = (h * 131 + Int64(header[i]) * 7 + Int64(nodeType[i])) % modV }
        ck = (ck * 31 + h) % modV
    }
    print("\(totalLoops)\n\(ck)")
}

run()
