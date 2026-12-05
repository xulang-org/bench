func run() {
    let n = 8192, m = 98304, iters = 150
    let damp = 0.85

    var uArr = [Int](repeating: 0, count: m)
    var vArr = [Int](repeating: 0, count: m)
    var outDeg = [Int](repeating: 0, count: n)
    var inDeg = [Int](repeating: 0, count: n)

    var rng: Int64 = 123456789
    for i in 0..<m {
        rng = (rng * 1103515245 + 12345) & 2147483647
        let u: Int
        if (rng & 3) == 0 {
            rng = (rng * 1103515245 + 12345) & 2147483647
            u = Int(rng & 255)
        } else {
            u = Int((rng >> 8) & 8191)
        }
        rng = (rng * 1103515245 + 12345) & 2147483647
        var v = Int((rng >> 8) & 8191)
        if v == u { v = (v + 1) & 8191 }
        uArr[i] = u
        vArr[i] = v
        outDeg[u] += 1
        inDeg[v] += 1
    }

    var rowPtr = [Int](repeating: 0, count: n + 1)
    var curPos = [Int](repeating: 0, count: n)
    var accP = 0
    for i in 0..<n {
        curPos[i] = accP
        accP += inDeg[i]
        rowPtr[i + 1] = accP
    }
    var colIdx = [Int](repeating: 0, count: m)
    for i in 0..<m {
        let v = vArr[i]
        colIdx[curPos[v]] = uArr[i]
        curPos[v] += 1
    }

    var dangling = [Int]()
    for i in 0..<n { if outDeg[i] == 0 { dangling.append(i) } }

    let invN = 1.0 / Double(n)
    let baseScore = (1.0 - damp) * invN
    var scores = [Double](repeating: invN, count: n)
    var nextScores = [Double](repeating: 0.0, count: n)
    var contrib = [Double](repeating: 0.0, count: n)

    var lastL1 = 0.0
    for _ in 0..<iters {
        var dsum = 0.0
        for di in dangling { dsum += scores[di] }
        let dTerm = baseScore + damp * dsum * invN
        for i in 0..<n {
            let od = outDeg[i]
            contrib[i] = (od > 0) ? (scores[i] / Double(od)) : 0.0
        }
        var l1 = 0.0
        for v in 0..<n {
            var sum = 0.0
            for e in rowPtr[v]..<rowPtr[v + 1] { sum += contrib[colIdx[e]] }
            let ns = dTerm + damp * sum
            nextScores[v] = ns
            l1 += abs(ns - scores[v])
        }
        for i in 0..<n { scores[i] = nextScores[i] }
        lastL1 = l1
    }

    var topID = 0
    var topVal = scores[0], topSum = 0.0
    for i in 0..<n {
        if scores[i] > topVal { topVal = scores[i]; topID = i }
        if (i & 31) == 0 { topSum += scores[i] }
    }
    let scaled = lastL1 * 10000000.0 + topSum * 10000000.0 + topVal * 10000000.0
    print("\(topID)\n\(Int64((scaled + 0.5).rounded(.down)))")
}

run()
