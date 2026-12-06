package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const nRules = 64
	const vocab = 256 + nRules

	leftTok := make([]int64, nRules)
	rightTok := make([]int64, nRules)
	seedsL := []int64{116, 101, 105, 97, 111, 114, 101, 115, 116, 97, 105, 111, 100, 110, 108, 99, 112, 109, 102, 103, 117, 118, 119, 121, 32, 44, 46, 58, 48, 49, 50, 61}
	seedsR := []int64{104, 32, 110, 110, 110, 101, 114, 32, 105, 116, 115, 114, 32, 100, 101, 111, 114, 97, 111, 101, 115, 101, 104, 32, 116, 32, 32, 32, 48, 48, 48, 32}

	pairRank := make([]int64, vocab*vocab)
	for i := range pairRank {
		pairRank[i] = -1
	}

	var rng int64 = 13572468
	for i := int64(0); i < nRules; i++ {
		var l, r int64
		if i < 32 {
			l = seedsL[i]
			r = seedsR[i]
		} else {
			rng = (rng*1103515245 + 12345) & 2147483647
			l = 256 + (rng % i)
			rng = (rng*1103515245 + 12345) & 2147483647
			if (rng & 1) == 0 {
				r = 97 + ((rng >> 4) % 26)
			} else {
				r = 256 + ((rng >> 4) % i)
			}
		}
		for pairRank[l*vocab+r] != -1 {
			r = (r + 1) % (256 + i)
			if r < 32 {
				r = 32
			}
		}
		leftTok[i] = l
		rightTok[i] = r
		pairRank[l*vocab+r] = i
	}

	const nBytes = 2048
	wordsStr := "the internet and one resting for compiler data : 001020, state. "
	corpus := make([]int64, nBytes)
	for i := 0; i < nBytes; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		if (rng % 5) != 0 {
			corpus[i] = int64(wordsStr[i&63])
		} else {
			corpus[i] = 97 + ((rng >> 8) % 26)
		}
	}

	buf := make([]int64, nBytes)
	nextBuf := make([]int64, nBytes)
	dec := make([]int64, nBytes)
	stk := make([]int64, nBytes)

	var totalTokens int64
	var ck int64
	for rep := int64(0); rep < 120; rep++ {
		for i := int64(0); i < nBytes; i++ {
			b := corpus[(i+rep*17)&(nBytes-1)]
			if (i & 31) == 0 {
				b = 97 + ((b + rep) % 26)
			}
			buf[i] = b
		}
		blen := int64(nBytes)
		for blen >= 2 {
			var bestRank int64 = 999999
			var bestL, bestR int64 = -1, -1
			for i := int64(0); i < blen-1; i++ {
				rk := pairRank[buf[i]*vocab+buf[i+1]]
				if rk >= 0 && rk < bestRank {
					bestRank = rk
					bestL = buf[i]
					bestR = buf[i+1]
				}
			}
			if bestRank == 999999 {
				break
			}
			merged := 256 + bestRank
			var nlen int64
			i := int64(0)
			for i < blen {
				if i+1 < blen && buf[i] == bestL && buf[i+1] == bestR {
					nextBuf[nlen] = merged
					nlen++
					i += 2
				} else {
					nextBuf[nlen] = buf[i]
					nlen++
					i++
				}
			}
			for j := int64(0); j < nlen; j++ {
				buf[j] = nextBuf[j]
			}
			blen = nlen
		}

		totalTokens += blen
		var dlen int64
		for i := int64(0); i < blen; i++ {
			sp := 1
			stk[0] = buf[i]
			for sp > 0 {
				sp--
				t := stk[sp]
				if t < 256 {
					dec[dlen] = t
					dlen++
				} else {
					ri := t - 256
					stk[sp] = rightTok[ri]
					stk[sp+1] = leftTok[ri]
					sp += 2
				}
			}
		}
		if dlen != nBytes {
			return
		}
		for i := int64(0); i < nBytes; i++ {
			orig := corpus[(i+rep*17)&(nBytes-1)]
			if (i & 31) == 0 {
				orig = 97 + ((orig + rep) % 26)
			}
			if dec[i] != orig {
				return
			}
		}
		h := blen
		for i := int64(0); i < blen; i++ {
			h = (h*131 + buf[i]) % modV
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Printf("%d\n%d\n", totalTokens, ck)
}
