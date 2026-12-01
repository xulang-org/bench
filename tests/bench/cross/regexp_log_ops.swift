import Foundation

func buildText(_ rows: Int64) -> String {
    var out = ""
    var i: Int64 = 0
    while i < rows {
        let id = String(i + 100)
        let maj = String((i % 9) + 1)
        let mn = String((i * 7 + 3) % 99)
        out += "node_id=\(id), region=us_east_\(maj); ver=\(maj).\(mn) | tags=alpha,beta,gamma\n"
        i += 1
    }
    return out
}

func runBench() {
    guard #available(macOS 13.0, *) else {
        fatalError("Regex requires macOS 13.0+")
    }
    do {
        let reKV = try Regex("[a-zA-Z_][a-zA-Z0-9_]*=[0-9]+")
        let reSep = try Regex("[,;| \\n]+")
        let reVer = try Regex("([0-9]+)\\.([0-9]+)")

        let text = buildText(36)
        var count: Int64 = 0
        var checksum: Int64 = 0
        var i: Int64 = 0
        while i < 1200 {
            let matches = text.matches(of: reKV)
            count += Int64(matches.count)
            checksum += Int64(matches.count)
            if let first = matches.first, let last = matches.last {
                checksum += Int64(text[first.range].utf8.count + text[last.range].utf8.count)
            }

            let parts = text.split(separator: reSep, omittingEmptySubsequences: false)
            count += Int64(parts.count)
            checksum += Int64(parts.count)
            if let firstPart = parts.first {
                checksum += Int64(firstPart.utf8.count)
            }

            let r1 = text.replacing(reVer) { match in
                let g1 = match.output[1].substring ?? ""
                let g2 = match.output[2].substring ?? ""
                return "v\(g1):\(g2)"
            }
            let r2 = r1.replacing(reKV, with: "KEY=0")
            checksum += Int64(r1.utf8.count + r2.utf8.count)
            let u = r2.utf8
            if let b0 = u.first, let bn = u.last {
                checksum += Int64(b0) + Int64(bn)
            }
            i += 1
        }
        print(count)
        print(checksum)
    } catch {
        fatalError("regex error: \(error)")
    }
}

runBench()
