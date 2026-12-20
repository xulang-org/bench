package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const nPairs = 120
	const seqLen = 256
	const matchS int64 = 3
	const mismatchS int64 = -2
	const gapOpen int64 = -5
	const gapExt int64 = -1

	seqA := make([]int64, seqLen)
	seqB := make([]int64, seqLen)
	hPrev := make([]int64, seqLen+1)
	hCurr := make([]int64, seqLen+1)
	eRow := make([]int64, seqLen+1)

	var rng int64 = 192837465
	var totalBest int64
	var ck int64

	for pair := 0; pair < nPairs; pair++ {
		for i := 0; i < seqLen; i++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			b := (rng >> 8) & 3
			seqA[i] = b
			rng = (rng*1103515245 + 12345) & 2147483647
			if (rng % 5) == 0 {
				seqB[i] = (b + 1 + ((rng >> 4) % 3)) & 3
			} else {
				seqB[i] = b
			}
		}
		for i := 0; i <= seqLen; i++ {
			hPrev[i] = 0
			eRow[i] = -1000000
		}

		var bestScore, bestEndI, bestEndJ int64
		for r := 1; r <= seqLen; r++ {
			ai := seqA[r-1]
			hCurr[0] = 0
			var f int64 = -1000000
			for c := 1; c <= seqLen; c++ {
				sub := mismatchS
				if ai == seqB[c-1] {
					sub = matchS
				}
				e1 := hPrev[c] + gapOpen
				e2 := eRow[c] + gapExt
				ev := e1
				if e2 > ev {
					ev = e2
				}
				eRow[c] = ev

				f1 := hCurr[c-1] + gapOpen
				f2 := f + gapExt
				f = f1
				if f2 > f {
					f = f2
				}

				hv := hPrev[c-1] + sub
				if ev > hv {
					hv = ev
				}
				if f > hv {
					hv = f
				}
				if hv < 0 {
					hv = 0
				}
				hCurr[c] = hv
				if hv > bestScore {
					bestScore = hv
					bestEndI = int64(r)
					bestEndJ = int64(c)
				}
			}
			copy(hPrev, hCurr)
		}
		totalBest += bestScore
		ck = (ck*31 + bestScore*17 + bestEndI*7 + bestEndJ) % modV
	}
	fmt.Println(totalBest)
	fmt.Println(ck)
}
