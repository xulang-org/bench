struct Main {
    static let modV: Int64 = 1000000007
    static let nChunks = 64
    static let words = 64
    static let arrayMax = 64
    static let nMaps = 48

    static func bitsToArray(_ bpool: [UInt64], _ boff: Int, _ arr: inout [Int64], _ aoff: Int) -> Int {
        var cnt = 0
        var w = 0
        while w < words {
            var word = bpool[boff + w]
            while word != 0 {
                let tz = word.trailingZeroBitCount
                arr[aoff + cnt] = Int64(w * 64 + tz)
                cnt += 1
                word &= word &- 1
            }
            w += 1
        }
        return cnt
    }

    static func cCopy(_ kind: inout [Int], _ alen: inout [Int], _ arr: inout [Int64], _ bpool: inout [UInt64], _ src: Int, _ dst: Int) {
        let k = kind[src]
        kind[dst] = k
        alen[dst] = alen[src]
        let so = src * 64, doff = dst * 64
        if k == 1 {
            let n = alen[src]; var i = 0
            while i < n { arr[doff + i] = arr[so + i]; i += 1 }
        } else if k == 2 {
            var w = 0
            while w < words { bpool[doff + w] = bpool[so + w]; w += 1 }
        }
    }

    static func cAnd(_ kind: inout [Int], _ alen: inout [Int], _ arr: inout [Int64], _ bpool: inout [UInt64], _ ia: Int, _ ib: Int, _ dst: Int) {
        let ka = kind[ia], kb = kind[ib]
        if ka == 0 || kb == 0 { kind[dst] = 0; alen[dst] = 0; return }
        let aoA = ia * 64, aoB = ib * 64, aoD = dst * 64
        if ka == 1 && kb == 1 {
            let la = alen[ia], lb = alen[ib]; var i = 0, j = 0, n = 0
            while i < la && j < lb {
                let va = arr[aoA + i], vb = arr[aoB + j]
                if va < vb { i += 1 } else if va > vb { j += 1 } else { arr[aoD + n] = va; n += 1; i += 1; j += 1 }
            }
            kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return
        }
        if ka == 1 && kb == 2 {
            let la = alen[ia]; var i = 0, n = 0
            while i < la {
                let v = Int(arr[aoA + i])
                if ((bpool[aoB + (v >> 6)] >> (v & 63)) & 1) != 0 { arr[aoD + n] = Int64(v); n += 1 }
                i += 1
            }
            kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return
        }
        if ka == 2 && kb == 1 {
            let lb = alen[ib]; var j = 0, n = 0
            while j < lb {
                let v = Int(arr[aoB + j])
                if ((bpool[aoA + (v >> 6)] >> (v & 63)) & 1) != 0 { arr[aoD + n] = Int64(v); n += 1 }
                j += 1
            }
            kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return
        }
        var card = 0, w = 0
        while w < words {
            let val = bpool[aoA + w] & bpool[aoB + w]
            bpool[aoD + w] = val
            card += val.nonzeroBitCount
            w += 1
        }
        if card == 0 { kind[dst] = 0; alen[dst] = 0 }
        else if card <= arrayMax { kind[dst] = 1; alen[dst] = bitsToArray(bpool, aoD, &arr, aoD) }
        else { kind[dst] = 2; alen[dst] = card }
    }

    static func cOr(_ kind: inout [Int], _ alen: inout [Int], _ arr: inout [Int64], _ bpool: inout [UInt64], _ ia: Int, _ ib: Int, _ dst: Int, _ tmp: inout [Int64]) {
        let ka = kind[ia], kb = kind[ib]
        if ka == 0 { cCopy(&kind, &alen, &arr, &bpool, ib, dst); return }
        if kb == 0 { cCopy(&kind, &alen, &arr, &bpool, ia, dst); return }
        let aoA = ia * 64, aoB = ib * 64, aoD = dst * 64
        if ka == 1 && kb == 1 {
            let la = alen[ia], lb = alen[ib]; var i = 0, j = 0, n = 0
            while i < la && j < lb {
                let va = arr[aoA + i], vb = arr[aoB + j]
                if va < vb { tmp[n] = va; n += 1; i += 1 }
                else if va > vb { tmp[n] = vb; n += 1; j += 1 }
                else { tmp[n] = va; n += 1; i += 1; j += 1 }
            }
            while i < la { tmp[n] = arr[aoA + i]; n += 1; i += 1 }
            while j < lb { tmp[n] = arr[aoB + j]; n += 1; j += 1 }
            if n <= arrayMax {
                kind[dst] = 1; alen[dst] = n
                var t = 0; while t < n { arr[aoD + t] = tmp[t]; t += 1 }
            } else {
                kind[dst] = 2; alen[dst] = n
                var w = 0; while w < words { bpool[aoD + w] = 0; w += 1 }
                var t = 0; while t < n { let v = Int(tmp[t]); bpool[aoD + (v >> 6)] |= UInt64(1) << (v & 63); t += 1 }
            }
            return
        }
        if ka == 1 && kb == 2 {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoB + w]; w += 1 }
            let la = alen[ia]; var i = 0
            while i < la { let v = Int(arr[aoA + i]); bpool[aoD + (v >> 6)] |= UInt64(1) << (v & 63); i += 1 }
            var card = 0; w = 0; while w < words { card += bpool[aoD + w].nonzeroBitCount; w += 1 }
            kind[dst] = 2; alen[dst] = card; return
        }
        if ka == 2 && kb == 1 {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoA + w]; w += 1 }
            let lb = alen[ib]; var j = 0
            while j < lb { let v = Int(arr[aoB + j]); bpool[aoD + (v >> 6)] |= UInt64(1) << (v & 63); j += 1 }
            var card = 0; w = 0; while w < words { card += bpool[aoD + w].nonzeroBitCount; w += 1 }
            kind[dst] = 2; alen[dst] = card; return
        }
        var card = 0, w = 0
        while w < words {
            let val = bpool[aoA + w] | bpool[aoB + w]
            bpool[aoD + w] = val
            card += val.nonzeroBitCount
            w += 1
        }
        kind[dst] = 2; alen[dst] = card
    }

    static func cAndNot(_ kind: inout [Int], _ alen: inout [Int], _ arr: inout [Int64], _ bpool: inout [UInt64], _ ia: Int, _ ib: Int, _ dst: Int) {
        let ka = kind[ia], kb = kind[ib]
        if ka == 0 { kind[dst] = 0; alen[dst] = 0; return }
        if kb == 0 { cCopy(&kind, &alen, &arr, &bpool, ia, dst); return }
        let aoA = ia * 64, aoB = ib * 64, aoD = dst * 64
        if ka == 1 && kb == 1 {
            let la = alen[ia], lb = alen[ib]; var i = 0, j = 0, n = 0
            while i < la && j < lb {
                let va = arr[aoA + i], vb = arr[aoB + j]
                if va < vb { arr[aoD + n] = va; n += 1; i += 1 }
                else if va > vb { j += 1 }
                else { i += 1; j += 1 }
            }
            while i < la { arr[aoD + n] = arr[aoA + i]; n += 1; i += 1 }
            kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return
        }
        if ka == 1 && kb == 2 {
            let la = alen[ia]; var i = 0, n = 0
            while i < la {
                let v = Int(arr[aoA + i])
                if ((bpool[aoB + (v >> 6)] >> (v & 63)) & 1) == 0 { arr[aoD + n] = Int64(v); n += 1 }
                i += 1
            }
            kind[dst] = n == 0 ? 0 : 1; alen[dst] = n; return
        }
        var card = 0
        if ka == 2 && kb == 1 {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoA + w]; w += 1 }
            let lb = alen[ib]; var j = 0
            while j < lb { let v = Int(arr[aoB + j]); bpool[aoD + (v >> 6)] &= ~(UInt64(1) << (v & 63)); j += 1 }
            w = 0; while w < words { card += bpool[aoD + w].nonzeroBitCount; w += 1 }
        } else {
            var w = 0
            while w < words {
                let val = bpool[aoA + w] & ~bpool[aoB + w]
                bpool[aoD + w] = val
                card += val.nonzeroBitCount
                w += 1
            }
        }
        if card == 0 { kind[dst] = 0; alen[dst] = 0 }
        else if card <= arrayMax { kind[dst] = 1; alen[dst] = bitsToArray(bpool, aoD, &arr, aoD) }
        else { kind[dst] = 2; alen[dst] = card }
    }

    static func cXor(_ kind: inout [Int], _ alen: inout [Int], _ arr: inout [Int64], _ bpool: inout [UInt64], _ ia: Int, _ ib: Int, _ dst: Int, _ tmp: inout [Int64]) {
        let ka = kind[ia], kb = kind[ib]
        if ka == 0 { cCopy(&kind, &alen, &arr, &bpool, ib, dst); return }
        if kb == 0 { cCopy(&kind, &alen, &arr, &bpool, ia, dst); return }
        let aoA = ia * 64, aoB = ib * 64, aoD = dst * 64
        if ka == 1 && kb == 1 {
            let la = alen[ia], lb = alen[ib]; var i = 0, j = 0, n = 0
            while i < la && j < lb {
                let va = arr[aoA + i], vb = arr[aoB + j]
                if va < vb { tmp[n] = va; n += 1; i += 1 }
                else if va > vb { tmp[n] = vb; n += 1; j += 1 }
                else { i += 1; j += 1 }
            }
            while i < la { tmp[n] = arr[aoA + i]; n += 1; i += 1 }
            while j < lb { tmp[n] = arr[aoB + j]; n += 1; j += 1 }
            if n == 0 { kind[dst] = 0; alen[dst] = 0 }
            else if n <= arrayMax {
                kind[dst] = 1; alen[dst] = n
                var t = 0; while t < n { arr[aoD + t] = tmp[t]; t += 1 }
            } else {
                kind[dst] = 2; alen[dst] = n
                var w = 0; while w < words { bpool[aoD + w] = 0; w += 1 }
                var t = 0; while t < n { let v = Int(tmp[t]); bpool[aoD + (v >> 6)] |= UInt64(1) << (v & 63); t += 1 }
            }
            return
        }
        if ka == 1 && kb == 2 {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoB + w]; w += 1 }
            let la = alen[ia]; var i = 0
            while i < la { let v = Int(arr[aoA + i]); bpool[aoD + (v >> 6)] ^= UInt64(1) << (v & 63); i += 1 }
        } else if ka == 2 && kb == 1 {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoA + w]; w += 1 }
            let lb = alen[ib]; var j = 0
            while j < lb { let v = Int(arr[aoB + j]); bpool[aoD + (v >> 6)] ^= UInt64(1) << (v & 63); j += 1 }
        } else {
            var w = 0; while w < words { bpool[aoD + w] = bpool[aoA + w] ^ bpool[aoB + w]; w += 1 }
        }
        var card = 0, w = 0
        while w < words { card += bpool[aoD + w].nonzeroBitCount; w += 1 }
        if card == 0 { kind[dst] = 0; alen[dst] = 0 }
        else if card <= arrayMax { kind[dst] = 1; alen[dst] = bitsToArray(bpool, aoD, &arr, aoD) }
        else { kind[dst] = 2; alen[dst] = card }
    }

    static func cRank(_ kind: [Int], _ alen: [Int], _ arr: [Int64], _ bpool: [UInt64], _ idx: Int, _ limit: Int64) -> Int64 {
        let k = kind[idx]
        if k == 0 { return 0 }
        let off = idx * 64
        if k == 1 {
            var lo = 0, hi = alen[idx]
            while lo < hi {
                let mid = (lo + hi) >> 1
                if arr[off + mid] <= limit { lo = mid + 1 } else { hi = mid }
            }
            return Int64(lo)
        }
        let fullW = Int(limit >> 6), rem = Int(limit & 63)
        var r: Int64 = 0, w = 0
        while w < fullW { r += Int64(bpool[off + w].nonzeroBitCount); w += 1 }
        let mask: UInt64 = rem == 63 ? UInt64.max : ((UInt64(1) << (rem + 1)) - 1)
        r += Int64((bpool[off + fullW] & mask).nonzeroBitCount)
        return r
    }

    static func main() {
        let nSlots = nMaps * nChunks + 2
        let res1 = nMaps * nChunks
        let res2 = res1 + 1

        var kind = [Int](repeating: 0, count: nSlots)
        var alen = [Int](repeating: 0, count: nSlots)
        var arr = [Int64](repeating: 0, count: nSlots * 64)
        var bpool = [UInt64](repeating: 0, count: nSlots * 64)
        var tmp = [Int64](repeating: 0, count: 128)

        var rng: Int64 = 76543219
        var bi = 0
        while bi < nMaps {
            var c = 0
            while c < nChunks {
                let slot = bi * nChunks + c, soff = slot * 64
                rng = (rng * 1103515245 + 12345) & 2147483647
                let mode = (Int64(bi + c) + (rng >> 12)) % 5
                if mode == 0 {
                    kind[slot] = 0; alen[slot] = 0
                } else if mode == 1 || mode == 2 {
                    let cnt = Int(12 + ((rng >> 4) % 45))
                    var k = 0
                    while k < cnt {
                        rng = (rng * 1103515245 + 12345) & 2147483647
                        let v = Int((rng >> 8) & 4095)
                        bpool[soff + (v >> 6)] |= UInt64(1) << (v & 63)
                        k += 1
                    }
                    kind[slot] = 1
                    alen[slot] = bitsToArray(bpool, soff, &arr, soff)
                } else {
                    let cnt = Int(180 + ((rng >> 4) % 1020))
                    var card = 0, k = 0
                    while k < cnt {
                        rng = (rng * 1103515245 + 12345) & 2147483647
                        let v = Int((rng >> 8) & 4095)
                        let w = v >> 6
                        let m = UInt64(1) << (v & 63)
                        if (bpool[soff + w] & m) == 0 { bpool[soff + w] |= m; card += 1 }
                        k += 1
                    }
                    if card <= arrayMax {
                        kind[slot] = 1; alen[slot] = bitsToArray(bpool, soff, &arr, soff)
                    } else {
                        kind[slot] = 2; alen[slot] = card
                    }
                }
                c += 1
            }
            bi += 1
        }

        var totalCard: Int64 = 0, ck: Int64 = 0, q = 0
        while q < 600 {
            let a = (q * 7 + 3) % nMaps
            let b = (q * 13 + 11) % nMaps
            let cIdx = (q * 19 + 5) % nMaps
            let op = q & 3
            let limitVal = (Int64(q) * 4093 + 127) & 4095
            var qCard: Int64 = 0, qRank: Int64 = 0, qKinds: Int64 = 0, ch = 0
            while ch < nChunks {
                let sa = a * nChunks + ch, sb = b * nChunks + ch
                if op == 0 { cAnd(&kind, &alen, &arr, &bpool, sa, sb, res1) }
                else if op == 1 { cOr(&kind, &alen, &arr, &bpool, sa, sb, res1, &tmp) }
                else if op == 2 { cAndNot(&kind, &alen, &arr, &bpool, sa, sb, res1) }
                else { cXor(&kind, &alen, &arr, &bpool, sa, sb, res1, &tmp) }
                var outSlot = res1
                if (q & 1) == 0 {
                    let sc = cIdx * nChunks + ch
                    cAnd(&kind, &alen, &arr, &bpool, res1, sc, res2)
                    outSlot = res2
                }
                qCard += Int64(alen[outSlot])
                qRank += cRank(kind, alen, arr, bpool, outSlot, limitVal)
                qKinds = (qKinds * 3 + Int64(kind[outSlot])) % 997
                ch += 1
            }
            totalCard += qCard
            ck = (ck * 31 + qCard * 17 + qRank * 7 + qKinds) % modV
            q += 1
        }
        print(totalCard)
        print(ck)
    }
}
Main.main()
