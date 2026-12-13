struct Main {
    static let iv: [UInt32] = [
        0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
        0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19
    ]
    static let perm: [Int] = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]

    @inline(__always)
    static func rotr32(_ x: UInt32, _ n: UInt32) -> UInt32 {
        return (x >> n) | (x << (32 - n))
    }

    @inline(__always)
    static func b3G(_ st: inout [UInt32], _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ mx: UInt32, _ my: UInt32) {
        st[a] = st[a] &+ st[b] &+ mx
        st[d] = rotr32(st[d] ^ st[a], 16)
        st[c] = st[c] &+ st[d]
        st[b] = rotr32(st[b] ^ st[c], 12)
        st[a] = st[a] &+ st[b] &+ my
        st[d] = rotr32(st[d] ^ st[a], 8)
        st[c] = st[c] &+ st[d]
        st[b] = rotr32(st[b] ^ st[c], 7)
    }

    static func b3Compress(_ cv: [UInt32], _ m: inout [UInt32], _ mtmp: inout [UInt32], _ st: inout [UInt32], _ counter: UInt64, _ blockLen: UInt32, _ flags: UInt32, _ out: inout [UInt32]) {
        var i = 0
        while i < 8 { st[i] = cv[i]; i += 1 }
        st[8] = iv[0]; st[9] = iv[1]; st[10] = iv[2]; st[11] = iv[3]
        st[12] = UInt32(truncatingIfNeeded: counter)
        st[13] = UInt32(truncatingIfNeeded: counter >> 32)
        st[14] = blockLen
        st[15] = flags

        var r = 0
        while r < 7 {
            b3G(&st, 0, 4, 8, 12, m[0], m[1])
            b3G(&st, 1, 5, 9, 13, m[2], m[3])
            b3G(&st, 2, 6, 10, 14, m[4], m[5])
            b3G(&st, 3, 7, 11, 15, m[6], m[7])
            b3G(&st, 0, 5, 10, 15, m[8], m[9])
            b3G(&st, 1, 6, 11, 12, m[10], m[11])
            b3G(&st, 2, 7, 8, 13, m[12], m[13])
            b3G(&st, 3, 4, 9, 14, m[14], m[15])
            if r < 6 {
                var k = 0
                while k < 16 { mtmp[k] = m[perm[k]]; k += 1 }
                k = 0
                while k < 16 { m[k] = mtmp[k]; k += 1 }
            }
            r += 1
        }
        i = 0
        while i < 8 { out[i] = st[i] ^ st[i + 8]; i += 1 }
    }

    static func main() {
        let bufLen = 32768
        let nChunks = bufLen / 1024
        let rounds = 60
        var buf = [UInt8](repeating: 0, count: bufLen)
        var i = 0
        while i < bufLen {
            buf[i] = UInt8((i * 31 + 17) & 255)
            i += 1
        }

        var lastCV = iv
        var cv = [UInt32](repeating: 0, count: 8)
        var newCV = [UInt32](repeating: 0, count: 8)
        var m = [UInt32](repeating: 0, count: 16)
        var mtmp = [UInt32](repeating: 0, count: 16)
        var st = [UInt32](repeating: 0, count: 16)
        var cvStack = [UInt32](repeating: 0, count: 64 * 8)

        var totalChunks = 0
        var r = 0
        while r < rounds {
            var k = 0
            while k < 8 {
                let w = lastCV[k]
                let pos = (r * 997 + k * 4099) % (bufLen - 4)
                buf[pos] ^= UInt8(truncatingIfNeeded: w)
                buf[pos + 1] ^= UInt8(truncatingIfNeeded: w >> 8)
                buf[pos + 2] ^= UInt8(truncatingIfNeeded: w >> 16)
                buf[pos + 3] ^= UInt8(truncatingIfNeeded: w >> 24)
                k += 1
            }
            var sp = 0
            var cidx = 0
            while cidx < nChunks {
                k = 0
                while k < 8 { cv[k] = iv[k]; k += 1 }
                let base = cidx * 1024
                var blk = 0
                while blk < 16 {
                    let off = base + blk * 64
                    var wi = 0
                    while wi < 16 {
                        let bo = off + wi * 4
                        m[wi] = UInt32(buf[bo]) | (UInt32(buf[bo + 1]) << 8) | (UInt32(buf[bo + 2]) << 16) | (UInt32(buf[bo + 3]) << 24)
                        wi += 1
                    }
                    var fl: UInt32 = 0
                    if blk == 0 { fl |= 1 }
                    if blk == 15 { fl |= 2 }
                    b3Compress(cv, &m, &mtmp, &st, UInt64(cidx), 64, fl, &newCV)
                    k = 0
                    while k < 8 { cv[k] = newCV[k]; k += 1 }
                    blk += 1
                }
                var total = cidx + 1
                while (total & 1) == 0 && sp > 0 {
                    sp -= 1
                    let lOff = sp * 8
                    k = 0
                    while k < 8 {
                        m[k] = cvStack[lOff + k]
                        m[k + 8] = cv[k]
                        k += 1
                    }
                    var fl: UInt32 = 4
                    if cidx == nChunks - 1 && sp == 0 { fl |= 8 }
                    b3Compress(iv, &m, &mtmp, &st, 0, 64, fl, &newCV)
                    k = 0
                    while k < 8 { cv[k] = newCV[k]; k += 1 }
                    total >>= 1
                }
                let sOff = sp * 8
                k = 0
                while k < 8 { cvStack[sOff + k] = cv[k]; k += 1 }
                sp += 1
                cidx += 1
            }
            while sp > 1 {
                sp -= 1
                let rOff = sp * 8
                sp -= 1
                let lOff = sp * 8
                k = 0
                while k < 8 {
                    m[k] = cvStack[lOff + k]
                    m[k + 8] = cvStack[rOff + k]
                    k += 1
                }
                let fl: UInt32 = 4 | (sp == 0 ? 8 : 0)
                b3Compress(iv, &m, &mtmp, &st, 0, 64, fl, &newCV)
                k = 0
                while k < 8 { cvStack[lOff + k] = newCV[k]; k += 1 }
                sp += 1
            }
            k = 0
            while k < 8 { lastCV[k] = cvStack[k]; k += 1 }
            totalChunks += nChunks
            r += 1
        }

        print(totalChunks)
        let digits: [Character] = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f"]
        var hex = ""
        var w = 0
        while w < 8 {
            let v = lastCV[w]
            let bs = [Int(v & 255), Int((v >> 8) & 255), Int((v >> 16) & 255), Int((v >> 24) & 255)]
            var bi = 0
            while bi < 4 {
                hex.append(digits[(bs[bi] >> 4) & 15])
                hex.append(digits[bs[bi] & 15])
                bi += 1
            }
            w += 1
        }
        print(hex)
    }
}
Main.main()
