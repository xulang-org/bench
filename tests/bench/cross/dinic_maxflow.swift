struct Main {
    static let modV: Int64 = 1000000007
    static let nVerts = 512
    static let src = 0
    static let sink = 511
    static let layers = 15
    static let per = 34
    static let infCap: Int64 = 1000000000000
    static let maxEdges = 6600

    static func addEdge(
        _ head: inout [Int],
        _ to: inout [Int],
        _ cap: inout [Int64],
        _ nxt: inout [Int],
        _ ecnt: inout Int,
        _ u: Int,
        _ v: Int,
        _ c: Int64
    ) {
        let e = ecnt
        to[e] = v
        cap[e] = c
        nxt[e] = head[u]
        head[u] = e
        let e2 = e + 1
        to[e2] = u
        cap[e2] = 0
        nxt[e2] = head[v]
        head[v] = e2
        ecnt = e + 2
    }

    static func dfs(
        _ u: Int,
        _ pushed: Int64,
        _ to: [Int],
        _ cap: inout [Int64],
        _ nxt: [Int],
        _ level: [Int],
        _ cur: inout [Int]
    ) -> Int64 {
        if u == sink || pushed == 0 { return pushed }
        var e = cur[u]
        while e != -1 {
            cur[u] = e
            if cap[e] > 0 {
                let v = to[e]
                if level[v] == level[u] + 1 {
                    let mn = pushed < cap[e] ? pushed : cap[e]
                    let tr = dfs(v, mn, to, &cap, nxt, level, &cur)
                    if tr > 0 {
                        cap[e] -= tr
                        cap[e ^ 1] += tr
                        return tr
                    }
                }
            }
            e = nxt[e]
        }
        return 0
    }

    static func main() {
        var head = [Int](repeating: -1, count: nVerts)
        var to = [Int](repeating: 0, count: maxEdges)
        var cap = [Int64](repeating: 0, count: maxEdges)
        var nxt = [Int](repeating: -1, count: maxEdges)
        var level = [Int](repeating: -1, count: nVerts)
        var q = [Int](repeating: 0, count: nVerts)
        var cur = [Int](repeating: -1, count: nVerts)

        var totalFlow: Int64 = 0
        var ck: Int64 = 0

        for g in 0..<64 {
            var rng: Int64 = (1234567 + Int64(g) * 1000003) & 2147483647
            var ecnt = 0
            for i in 0..<nVerts { head[i] = -1 }

            for j in 0..<per {
                rng = (rng * 1103515245 + 12345) & 2147483647
                addEdge(&head, &to, &cap, &nxt, &ecnt, src, 1 + j, 80 + ((rng >> 8) % 320))
            }

            for L in 0..<layers {
                let base = 1 + L * per
                for j in 0..<per {
                    let u = base + j
                    if L + 1 < layers {
                        let nbase = 1 + (L + 1) * per
                        for k in 0..<5 {
                            rng = (rng * 1103515245 + 12345) & 2147483647
                            let dst = (j + k * 7 + Int((rng >> 16) % 5)) % per
                            addEdge(&head, &to, &cap, &nxt, &ecnt, u, nbase + dst, 12 + ((rng >> 8) % 110))
                        }
                    }
                    if L + 2 < layers && (j & 1) == 0 {
                        let sbase = 1 + (L + 2) * per
                        rng = (rng * 1103515245 + 12345) & 2147483647
                        let dst = (j + 11 + Int((rng >> 16) % 7)) % per
                        addEdge(&head, &to, &cap, &nxt, &ecnt, u, sbase + dst, 15 + ((rng >> 8) % 60))
                    }
                    rng = (rng * 1103515245 + 12345) & 2147483647
                    addEdge(&head, &to, &cap, &nxt, &ecnt, u, base + ((j + 1) % per), 5 + ((rng >> 8) % 45))
                }
            }

            let lbase = 1 + (layers - 1) * per
            for j in 0..<per {
                rng = (rng * 1103515245 + 12345) & 2147483647
                addEdge(&head, &to, &cap, &nxt, &ecnt, lbase + j, sink, 80 + ((rng >> 8) % 320))
            }

            var flow: Int64 = 0
            var phases: Int64 = 0
            while true {
                for i in 0..<nVerts { level[i] = -1 }
                level[src] = 0
                var qh = 0, qt = 1
                q[0] = src
                while qh < qt {
                    let u = q[qh]
                    qh += 1
                    var e = head[u]
                    while e != -1 {
                        if cap[e] > 0 {
                            let v = to[e]
                            if level[v] < 0 {
                                level[v] = level[u] + 1
                                q[qt] = v
                                qt += 1
                            }
                        }
                        e = nxt[e]
                    }
                }
                if level[sink] < 0 { break }
                phases += 1
                for i in 0..<nVerts { cur[i] = head[i] }
                while true {
                    let p = dfs(src, infCap, to, &cap, nxt, level, &cur)
                    if p == 0 { break }
                    flow += p
                }
            }
            totalFlow += flow
            ck = (ck * 31 + flow * 17 + phases * 7) % modV
        }

        print(totalFlow)
        print(ck)
    }
}
Main.main()
