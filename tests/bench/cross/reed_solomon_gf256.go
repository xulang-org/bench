package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const k = 10
	const n = 14
	const shardSz = 2048
	const nStripes = 64

	var gfExp [512]int
	var gfLog [256]int
	x := 1
	for i := 0; i < 255; i++ {
		gfExp[i] = x
		gfExp[i+255] = x
		gfLog[x] = i
		x <<= 1
		if x >= 256 {
			x ^= 285
		}
	}
	gfMul := func(a, b int) int {
		if a == 0 || b == 0 {
			return 0
		}
		return gfExp[gfLog[a]+gfLog[b]]
	}

	var encMat [n * k]int
	for r := 0; r < k; r++ {
		encMat[r*k+r] = 1
	}
	for r := 0; r < 4; r++ {
		for c := 0; c < k; c++ {
			denom := r ^ (4 + c)
			encMat[(k+r)*k+c] = gfExp[255-gfLog[denom]]
		}
	}

	data := make([]int, k*shardSz)
	shards := make([]int, n*shardSz)
	rec := make([]int, k*shardSz)
	var subMat [k * k]int
	var invMat [k * k]int
	var surv [k]int

	var rng int64 = 246813579
	var reconstructedBytes int64
	var ck int64

	for stripe := 0; stripe < nStripes; stripe++ {
		for i := 0; i < k*shardSz; i++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			v := int((rng >> 8) & 255)
			data[i] = v
			shards[i] = v
		}
		for p := 0; p < 4; p++ {
			dstOff := (k + p) * shardSz
			for i := 0; i < shardSz; i++ {
				shards[dstOff+i] = 0
			}
			for c := 0; c < k; c++ {
				coef := encMat[(k+p)*k+c]
				if coef != 0 {
					lc := gfLog[coef]
					srcOff := c * shardSz
					for i := 0; i < shardSz; i++ {
						d := data[srcOff+i]
						if d != 0 {
							shards[dstOff+i] ^= gfExp[lc+gfLog[d]]
						}
					}
				}
			}
		}

		dropStart := (stripe * 3) % n
		var isDrop [n]int
		for d := 0; d < 4; d++ {
			isDrop[(dropStart+d)%n] = 1
		}
		si := 0
		for i := 0; i < n; i++ {
			if isDrop[i] == 0 {
				surv[si] = i
				si++
			}
		}

		for r := 0; r < k; r++ {
			sr := surv[r]
			for c := 0; c < k; c++ {
				subMat[r*k+c] = encMat[sr*k+c]
				if r == c {
					invMat[r*k+c] = 1
				} else {
					invMat[r*k+c] = 0
				}
			}
		}

		for col := 0; col < k; col++ {
			piv := col
			for piv < k && subMat[piv*k+col] == 0 {
				piv++
			}
			if piv != col {
				for c := 0; c < k; c++ {
					subMat[col*k+c], subMat[piv*k+c] = subMat[piv*k+c], subMat[col*k+c]
					invMat[col*k+c], invMat[piv*k+c] = invMat[piv*k+c], invMat[col*k+c]
				}
			}
			invP := gfExp[255-gfLog[subMat[col*k+col]]]
			for c := 0; c < k; c++ {
				subMat[col*k+c] = gfMul(subMat[col*k+c], invP)
				invMat[col*k+c] = gfMul(invMat[col*k+c], invP)
			}
			for r := 0; r < k; r++ {
				if r != col && subMat[r*k+col] != 0 {
					fac := subMat[r*k+col]
					for c := 0; c < k; c++ {
						subMat[r*k+c] ^= gfMul(fac, subMat[col*k+c])
						invMat[r*k+c] ^= gfMul(fac, invMat[col*k+c])
					}
				}
			}
		}

		for r := 0; r < k; r++ {
			dstOff := r * shardSz
			for i := 0; i < shardSz; i++ {
				rec[dstOff+i] = 0
			}
			for c := 0; c < k; c++ {
				coef := invMat[r*k+c]
				if coef != 0 {
					lc := gfLog[coef]
					srcOff := surv[c] * shardSz
					for i := 0; i < shardSz; i++ {
						sv := shards[srcOff+i]
						if sv != 0 {
							rec[dstOff+i] ^= gfExp[lc+gfLog[sv]]
						}
					}
				}
			}
		}

		var h int64
		for i := 0; i < k*shardSz; i++ {
			if rec[i] != data[i] {
				fmt.Println(-1)
				return
			}
			if (i & 31) == 0 {
				h = (h*131 + int64(rec[i])) % modV
			}
		}
		reconstructedBytes += k * shardSz
		ck = (ck*31 + h) % modV
	}
	fmt.Println(reconstructedBytes)
	fmt.Println(ck)
}
