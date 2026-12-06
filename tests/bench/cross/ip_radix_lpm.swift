struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let nPrefixes = 16384
        let nLookups = 400000
        let maxNodes = 262144

        var ch0 = [Int32](repeating: -1, count: maxNodes)
        var ch1 = [Int32](repeating: -1, count: maxNodes)
        var nhop = [Int32](repeating: -1, count: maxNodes)
        var nNodes: Int32 = 1
        var rng: Int64 = 77553311

        for pi in 0..<nPrefixes {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let hi = rng & 65535
            rng = (rng * 1103515245 + 12345) & 2147483647
            let lo = rng & 65535
            let ip = (hi << 16) | lo
            let plen = 8 + Int((rng >> 16) % 25)
            let hop = Int32(1 + (pi & 1023))
            var cur = 0
            let limit = 32 - plen
            var b = 31
            while b >= limit {
                if ((ip >> b) & 1) == 0 {
                    if ch0[cur] == -1 { ch0[cur] = nNodes; nNodes += 1 }
                    cur = Int(ch0[cur])
                } else {
                    if ch1[cur] == -1 { ch1[cur] = nNodes; nNodes += 1 }
                    cur = Int(ch1[cur])
                }
                b -= 1
            }
            nhop[cur] = hop
        }

        var matched: Int64 = 0, ck: Int64 = 0
        for li in 0..<nLookups {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let hi = rng & 65535
            rng = (rng * 1103515245 + 12345) & 2147483647
            let lo = rng & 65535
            let ip = (hi << 16) | lo
            if (li % 100) == 0 {
                let plen = 12 + Int((rng >> 16) % 17)
                let hop = Int32(1025 + ((li / 100) & 511))
                var cur = 0
                let limit = 32 - plen
                var b = 31
                while b >= limit {
                    if ((ip >> b) & 1) == 0 {
                        if ch0[cur] == -1 { ch0[cur] = nNodes; nNodes += 1 }
                        cur = Int(ch0[cur])
                    } else {
                        if ch1[cur] == -1 { ch1[cur] = nNodes; nNodes += 1 }
                        cur = Int(ch1[cur])
                    }
                    b -= 1
                }
                nhop[cur] = hop
            }
            var cur: Int32 = 0
            var bestHop: Int32 = -1
            var b = 31
            while b >= 0 && cur != -1 {
                let cu = Int(cur)
                if nhop[cu] != -1 { bestHop = nhop[cu] }
                cur = (((ip >> b) & 1) == 0) ? ch0[cu] : ch1[cu]
                b -= 1
            }
            if cur != -1 && nhop[Int(cur)] != -1 { bestHop = nhop[Int(cur)] }
            if bestHop != -1 {
                matched += 1
                ck = (ck * 31 + Int64(bestHop)) % modV
            }
        }
        print(matched)
        print(ck)
    }
}
Main.main()
