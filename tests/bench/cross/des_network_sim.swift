struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let nNodes = 32, nPkts: Int64 = 65000, maxEv = 65536

        var linkFree = [Int64](repeating: 0, count: nNodes * 4)
        var evT = [Int64](repeating: 0, count: maxEv)
        var evID = [Int64](repeating: 0, count: maxEv)
        var evNode = [Int](repeating: 0, count: maxEv)
        var evDst = [Int](repeating: 0, count: maxEv)
        var evHops = [Int](repeating: 0, count: maxEv)
        var hsz = 0

        func heapLess(_ i: Int, _ j: Int) -> Bool {
            if evT[i] != evT[j] { return evT[i] < evT[j] }
            return evID[i] < evID[j]
        }

        func heapPush(_ t: Int64, _ id: Int64, _ nd: Int, _ dst: Int, _ hops: Int) {
            var idx = hsz
            evT[idx] = t; evID[idx] = id; evNode[idx] = nd; evDst[idx] = dst; evHops[idx] = hops
            hsz += 1
            while idx > 0 {
                let par = (idx - 1) / 2
                if !heapLess(idx, par) { break }
                evT.swapAt(par, idx); evID.swapAt(par, idx); evNode.swapAt(par, idx)
                evDst.swapAt(par, idx); evHops.swapAt(par, idx)
                idx = par
            }
        }

        var rng: Int64 = 123987456
        for i in 0..<32 {
            rng = (rng * 1103515245 + 12345) & 2147483647
            let dst = (i + 5 + Int(rng % 27)) & 31
            heapPush(Int64(i * 7) + (rng & 15), Int64(i), i, dst, 0)
        }

        var nextPID: Int64 = 32
        var delivered: Int64 = 0, totalHops: Int64 = 0, ck: Int64 = 0

        while hsz > 0 {
            let now = evT[0], id = evID[0], cur = evNode[0], dst = evDst[0], hops = evHops[0]
            hsz -= 1
            if hsz > 0 {
                evT[0] = evT[hsz]; evID[0] = evID[hsz]; evNode[0] = evNode[hsz]; evDst[0] = evDst[hsz]; evHops[0] = evHops[hsz]
                var p = 0
                while true {
                    let lch = p * 2 + 1
                    if lch >= hsz { break }
                    var sm = lch, rch = lch + 1
                    if rch < hsz && heapLess(rch, lch) { sm = rch }
                    if !heapLess(sm, p) { break }
                    evT.swapAt(p, sm); evID.swapAt(p, sm); evNode.swapAt(p, sm)
                    evDst.swapAt(p, sm); evHops.swapAt(p, sm)
                    p = sm
                }
            }
            if hops == 0 && nextPID < nPkts {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let ndst = (cur + 3 + Int(rng % 29)) & 31
                let dt = 8 + ((rng >> 8) & 15)
                heapPush(now + dt, nextPID, cur, ndst, 0)
                nextPID += 1
            }
            if cur == dst {
                delivered += 1
                totalHops += Int64(hops)
                ck = (ck * 31 + id + Int64(hops) * 17 + (now & 4095)) % modV
            } else {
                let cr = cur >> 3, cc = cur & 7, dr = dst >> 3, dc = dst & 7
                var dir = 0, nxt = cur
                if cc < dc { dir = 3; nxt = cur + 1 }
                else if cc > dc { dir = 2; nxt = cur - 1 }
                else if cr < dr { dir = 1; nxt = cur + 8 }
                else { dir = 0; nxt = cur - 8 }
                let lidx = cur * 4 + dir
                let txStart = linkFree[lidx] > now ? linkFree[lidx] : now
                let txDone = txStart + 3 + (id & 3)
                linkFree[lidx] = txDone
                heapPush(txDone + 5, id, nxt, dst, hops + 1)
            }
        }
        print(delivered)
        print((ck * 13 + totalHops) % modV)
    }
}
Main.main()
