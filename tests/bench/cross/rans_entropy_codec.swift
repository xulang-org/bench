struct Main {
    static func main() {
        let modV: Int64 = 1000000007
        let probBits: Int64 = 12
        let probScale: Int64 = 4096
        let ransL: Int64 = 8388608
        let nSym = 64

        var rawW = [Int64](repeating: 0, count: nSym)
        var freq = [Int64](repeating: 0, count: nSym)
        var cdf = [Int64](repeating: 0, count: nSym + 1)
        var symLut = [Int](repeating: 0, count: 4096)

        var rawSum: Int64 = 0
        var s = 0
        while s < nSym {
            let w: Int64 = (6400 / Int64(s + 4)) + 1
            rawW[s] = w
            rawSum += w
            s += 1
        }
        var used: Int64 = 0
        s = 0
        while s < nSym {
            var f = (rawW[s] * probScale) / rawSum
            if f < 1 { f = 1 }
            freq[s] = f
            used += f
            s += 1
        }
        freq[0] += probScale - used

        cdf[0] = 0
        s = 0
        while s < nSym {
            let c0 = Int(cdf[s])
            let c1 = Int(cdf[s] + freq[s])
            cdf[s + 1] = Int64(c1)
            var k = c0
            while k < c1 {
                symLut[k] = s
                k += 1
            }
            s += 1
        }

        let n = 65536
        let rounds = 20
        var src = [Int](repeating: 0, count: n)
        var dec = [Int](repeating: 0, count: n)
        var outBytes = [UInt8](repeating: 0, count: n * 2 + 16)

        var rng: Int64 = 42198765
        var totalCompressed: Int64 = 0
        var ck: Int64 = 0
        var r = 0
        while r < rounds {
            var i = 0
            while i < n {
                rng = (rng * 1103515245 + 12345) & 2147483647
                let slot = Int((rng >> 10) & 4095)
                if (i & 31) == 0 {
                    src[i] = (slot + r) & 63
                } else {
                    src[i] = symLut[slot]
                }
                i += 1
            }

            var state = ransL
            var outLen = 0
            i = n - 1
            while i >= 0 {
                let sym = src[i]
                let fs = freq[sym]
                let xMax = ((ransL >> probBits) << 8) * fs
                while state >= xMax {
                    outBytes[outLen] = UInt8(state & 255)
                    outLen += 1
                    state >>= 8
                }
                state = (state / fs) * probScale + cdf[sym] + (state % fs)
                i -= 1
            }
            var fb = 0
            while fb < 4 {
                outBytes[outLen] = UInt8(state & 255)
                outLen += 1
                state >>= 8
                fb += 1
            }
            totalCompressed += Int64(outLen)

            var pos = outLen
            pos -= 1; let b3 = Int64(outBytes[pos])
            pos -= 1; let b2 = Int64(outBytes[pos])
            pos -= 1; let b1 = Int64(outBytes[pos])
            pos -= 1; let b0 = Int64(outBytes[pos])
            var dstate = (b3 << 24) | (b2 << 16) | (b1 << 8) | b0

            var roundCk: Int64 = 0
            i = 0
            while i < n {
                let slot = Int(dstate & 4095)
                let sym = symLut[slot]
                dec[i] = sym
                dstate = freq[sym] * (dstate >> probBits) + Int64(slot) - cdf[sym]
                while dstate < ransL {
                    pos -= 1
                    dstate = (dstate << 8) | Int64(outBytes[pos])
                }
                if sym != src[i] { fatalError("mismatch") }
                roundCk = (roundCk * 31 + Int64(sym) + 1) % modV
                i += 1
            }
            if pos != 0 || dstate != ransL { fatalError("state") }
            ck = (ck * 131 + roundCk + Int64(outLen)) % modV
            r += 1
        }

        print(totalCompressed)
        print(ck)
    }
}
Main.main()
