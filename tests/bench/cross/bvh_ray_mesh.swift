import Foundation

struct Main {
    static let modV: Int64 = 1000000007
    static let nTris = 1536
    static let maxNodes = 4096

    static func buildNode(
        _ start: Int,
        _ count: Int,
        _ tminX: [Double], _ tminY: [Double], _ tminZ: [Double],
        _ tmaxX: [Double], _ tmaxY: [Double], _ tmaxZ: [Double],
        _ tcx: [Double], _ tcy: [Double], _ tcz: [Double],
        _ bminX: inout [Double], _ bminY: inout [Double], _ bminZ: inout [Double],
        _ bmaxX: inout [Double], _ bmaxY: inout [Double], _ bmaxZ: inout [Double],
        _ nLeft: inout [Int], _ nRight: inout [Int],
        _ nStart: inout [Int], _ nCount: inout [Int],
        _ order: inout [Int], _ nodeCnt: inout Int
    ) -> Int {
        let nid = nodeCnt
        nodeCnt += 1
        var x0 = 1e30, y0 = 1e30, z0 = 1e30
        var x1 = -1e30, y1 = -1e30, z1 = -1e30
        var cx0 = 1e30, cy0 = 1e30, cz0 = 1e30
        var cx1 = -1e30, cy1 = -1e30, cz1 = -1e30

        for i in start..<(start + count) {
            let t = order[i]
            if tminX[t] < x0 { x0 = tminX[t] }
            if tminY[t] < y0 { y0 = tminY[t] }
            if tminZ[t] < z0 { z0 = tminZ[t] }
            if tmaxX[t] > x1 { x1 = tmaxX[t] }
            if tmaxY[t] > y1 { y1 = tmaxY[t] }
            if tmaxZ[t] > z1 { z1 = tmaxZ[t] }
            if tcx[t] < cx0 { cx0 = tcx[t] }
            if tcy[t] < cy0 { cy0 = tcy[t] }
            if tcz[t] < cz0 { cz0 = tcz[t] }
            if tcx[t] > cx1 { cx1 = tcx[t] }
            if tcy[t] > cy1 { cy1 = tcy[t] }
            if tcz[t] > cz1 { cz1 = tcz[t] }
        }
        bminX[nid] = x0; bminY[nid] = y0; bminZ[nid] = z0
        bmaxX[nid] = x1; bmaxY[nid] = y1; bmaxZ[nid] = z1

        if count <= 4 {
            nLeft[nid] = -1; nRight[nid] = -1
            nStart[nid] = start; nCount[nid] = count
            return nid
        }
        let ex = cx1 - cx0, ey = cy1 - cy0, ez = cz1 - cz0
        let axis = (ey > ex && ey >= ez) ? 1 : ((ez > ex && ez > ey) ? 2 : 0)
        let mid = axis == 0 ? 0.5 * (cx0 + cx1) : (axis == 1 ? 0.5 * (cy0 + cy1) : 0.5 * (cz0 + cz1))

        var i = start, j = start + count - 1
        while i <= j {
            let t = order[i]
            let cval = axis == 0 ? tcx[t] : (axis == 1 ? tcy[t] : tcz[t])
            if cval < mid {
                i += 1
            } else {
                let tmp = order[i]; order[i] = order[j]; order[j] = tmp
                j -= 1
            }
        }
        var leftCnt = i - start
        if leftCnt == 0 || leftCnt == count { leftCnt = count / 2 }
        nStart[nid] = 0; nCount[nid] = 0
        nLeft[nid] = buildNode(start, leftCnt, tminX, tminY, tminZ, tmaxX, tmaxY, tmaxZ, tcx, tcy, tcz, &bminX, &bminY, &bminZ, &bmaxX, &bmaxY, &bmaxZ, &nLeft, &nRight, &nStart, &nCount, &order, &nodeCnt)
        nRight[nid] = buildNode(start + leftCnt, count - leftCnt, tminX, tminY, tminZ, tmaxX, tmaxY, tmaxZ, tcx, tcy, tcz, &bminX, &bminY, &bminZ, &bmaxX, &bmaxY, &bmaxZ, &nLeft, &nRight, &nStart, &nCount, &order, &nodeCnt)
        return nid
    }

    static func main() {
        var v0x = [Double](repeating: 0, count: nTris)
        var v0y = [Double](repeating: 0, count: nTris)
        var v0z = [Double](repeating: 0, count: nTris)
        var e1x = [Double](repeating: 0, count: nTris)
        var e1y = [Double](repeating: 0, count: nTris)
        var e1z = [Double](repeating: 0, count: nTris)
        var e2x = [Double](repeating: 0, count: nTris)
        var e2y = [Double](repeating: 0, count: nTris)
        var e2z = [Double](repeating: 0, count: nTris)
        var tminX = [Double](repeating: 0, count: nTris)
        var tminY = [Double](repeating: 0, count: nTris)
        var tminZ = [Double](repeating: 0, count: nTris)
        var tmaxX = [Double](repeating: 0, count: nTris)
        var tmaxY = [Double](repeating: 0, count: nTris)
        var tmaxZ = [Double](repeating: 0, count: nTris)
        var tcx = [Double](repeating: 0, count: nTris)
        var tcy = [Double](repeating: 0, count: nTris)
        var tcz = [Double](repeating: 0, count: nTris)
        var order = [Int](repeating: 0, count: nTris)

        var rng: Int64 = 98765431
        func nextF() -> Double {
            rng = (rng * 1103515245 + 12345) & 2147483647
            return Double((rng >> 7) & 65535) / 65536.0
        }

        var idx = 0
        for cl in 0..<24 {
            let gx = Double(cl % 4) - 1.5
            let gy = Double((cl / 4) % 3) - 1.0
            let gz = Double(cl / 12) - 0.5
            let cx = gx * 4.4 + (nextF() - 0.5) * 1.1
            let cy = gy * 4.2 + (nextF() - 0.5) * 1.1
            let cz = gz * 6.5 + (nextF() - 0.5) * 1.4
            for _ in 0..<64 {
                let ax = cx + (nextF() - 0.5) * 3.8
                let ay = cy + (nextF() - 0.5) * 3.6
                let az = cz + (nextF() - 0.5) * 3.8
                let bx = ax + (nextF() - 0.5) * 2.2 + 0.30
                let by = ay + (nextF() - 0.5) * 2.2 - 0.22
                let bz = az + (nextF() - 0.5) * 2.0 + 0.18
                let dx = ax + (nextF() - 0.5) * 2.2 - 0.18
                let dy = ay + (nextF() - 0.5) * 2.2 + 0.34
                let dz = az + (nextF() - 0.5) * 2.0 - 0.26
                v0x[idx] = ax; v0y[idx] = ay; v0z[idx] = az
                e1x[idx] = bx - ax; e1y[idx] = by - ay; e1z[idx] = bz - az
                e2x[idx] = dx - ax; e2y[idx] = dy - ay; e2z[idx] = dz - az
                tminX[idx] = min(ax, min(bx, dx)); tmaxX[idx] = max(ax, max(bx, dx))
                tminY[idx] = min(ay, min(by, dy)); tmaxY[idx] = max(ay, max(by, dy))
                tminZ[idx] = min(az, min(bz, dz)); tmaxZ[idx] = max(az, max(bz, dz))
                tcx[idx] = (ax + bx + dx) * (1.0 / 3.0)
                tcy[idx] = (ay + by + dy) * (1.0 / 3.0)
                tcz[idx] = (az + bz + dz) * (1.0 / 3.0)
                order[idx] = idx
                idx += 1
            }
        }

        var bminX = [Double](repeating: 0, count: maxNodes)
        var bminY = [Double](repeating: 0, count: maxNodes)
        var bminZ = [Double](repeating: 0, count: maxNodes)
        var bmaxX = [Double](repeating: 0, count: maxNodes)
        var bmaxY = [Double](repeating: 0, count: maxNodes)
        var bmaxZ = [Double](repeating: 0, count: maxNodes)
        var nLeft = [Int](repeating: -1, count: maxNodes)
        var nRight = [Int](repeating: -1, count: maxNodes)
        var nStart = [Int](repeating: 0, count: maxNodes)
        var nCount = [Int](repeating: 0, count: maxNodes)
        var nodeCnt = 0

        let root = buildNode(0, nTris, tminX, tminY, tminZ, tmaxX, tmaxY, tmaxZ, tcx, tcy, tcz, &bminX, &bminY, &bminZ, &bmaxX, &bmaxY, &bmaxZ, &nLeft, &nRight, &nStart, &nCount, &order, &nodeCnt)

        let ox = 0.137, oy = 0.271, oz = -24.113
        var hits: Int64 = 0, ck: Int64 = 0
        var stack = [Int](repeating: 0, count: 64)

        for py in 0..<200 {
            let vy = (Double(py) - 99.5) * 0.082 + 0.0013
            for px in 0..<200 {
                let vx = (Double(px) - 99.5) * 0.088 + 0.0017
                let vz = 24.0
                let invLen = 1.0 / (vx * vx + vy * vy + vz * vz).squareRoot()
                let dx = vx * invLen, dy = vy * invLen, dz = vz * invLen
                let idxX = 1.0 / dx, idxY = 1.0 / dy, idxZ = 1.0 / dz

                var bestT = 1e30
                var bestTri = -1
                var sp = 1
                stack[0] = root
                while sp > 0 {
                    sp -= 1
                    let nd = stack[sp]
                    let tx1 = (bminX[nd] - ox) * idxX
                    let tx2 = (bmaxX[nd] - ox) * idxX
                    var tmin = tx1 < tx2 ? tx1 : tx2
                    var tmax = tx1 < tx2 ? tx2 : tx1
                    let ty1 = (bminY[nd] - oy) * idxY
                    let ty2 = (bmaxY[nd] - oy) * idxY
                    if ty1 < ty2 { if ty1 > tmin { tmin = ty1 }; if ty2 < tmax { tmax = ty2 } }
                    else { if ty2 > tmin { tmin = ty2 }; if ty1 < tmax { tmax = ty1 } }
                    let tz1 = (bminZ[nd] - oz) * idxZ
                    let tz2 = (bmaxZ[nd] - oz) * idxZ
                    if tz1 < tz2 { if tz1 > tmin { tmin = tz1 }; if tz2 < tmax { tmax = tz2 } }
                    else { if tz2 > tmin { tmin = tz2 }; if tz1 < tmax { tmax = tz1 } }
                    if tmax < 0.0 || tmin > tmax || tmin >= bestT { continue }
                    let cnt = nCount[nd]
                    if cnt > 0 {
                        let st = nStart[nd]
                        for ii in st..<(st + cnt) {
                            let ti = order[ii]
                            let pxV = dy * e2z[ti] - dz * e2y[ti]
                            let pyV = dz * e2x[ti] - dx * e2z[ti]
                            let pzV = dx * e2y[ti] - dy * e2x[ti]
                            let det = e1x[ti] * pxV + e1y[ti] * pyV + e1z[ti] * pzV
                            if det > -1e-9 && det < 1e-9 { continue }
                            let invDet = 1.0 / det
                            let tvx = ox - v0x[ti], tvy = oy - v0y[ti], tvz = oz - v0z[ti]
                            let u = (tvx * pxV + tvy * pyV + tvz * pzV) * invDet
                            if u < 0.0 || u > 1.0 { continue }
                            let qx = tvy * e1z[ti] - tvz * e1y[ti]
                            let qy = tvz * e1x[ti] - tvx * e1z[ti]
                            let qz = tvx * e1y[ti] - tvy * e1x[ti]
                            let v = (dx * qx + dy * qy + dz * qz) * invDet
                            if v < 0.0 || u + v > 1.0 { continue }
                            let t = (e2x[ti] * qx + e2y[ti] * qy + e2z[ti] * qz) * invDet
                            if t > 1e-5 && t < bestT {
                                bestT = t
                                bestTri = ti
                            }
                        }
                    } else {
                        stack[sp] = nRight[nd]; sp += 1
                        stack[sp] = nLeft[nd]; sp += 1
                    }
                }
                if bestTri >= 0 {
                    hits += 1
                    let tq = Int64(floor(bestT * 100.0))
                    ck = (ck * 31 + Int64(bestTri) * 13 + tq) % modV
                }
            }
        }
        print(hits)
        print(ck)
    }
}
Main.main()
