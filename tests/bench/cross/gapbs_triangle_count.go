package main

import "fmt"

func sortSlice(arr []int, lo, hi int) {
	for i := lo + 1; i < hi; i++ {
		key := arr[i]
		j := i - 1
		for j >= lo && arr[j] > key {
			arr[j+1] = arr[j]
			j--
		}
		arr[j+1] = key
	}
}

func main() {
	const (
		modV int64 = 1000000007
		n          = 4096
		rawM       = 65536
	)
	rawU := make([]int, rawM)
	rawV := make([]int, rawM)
	rawDeg := make([]int, n)

	var rng int64 = 77112233
	for i := 0; i < rawM; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		var u, v int
		if (rng & 3) != 0 {
			rng = (rng*1103515245 + 12345) & 2147483647
			base := int(((rng >> 12) & 7) * 512)
			u = base + int(rng&255)
			rng = (rng*1103515245 + 12345) & 2147483647
			v = base + int(rng&255)
		} else {
			u = int((rng >> 8) & 4095)
			rng = (rng*1103515245 + 12345) & 2147483647
			v = int((rng >> 8) & 4095)
		}
		if u == v {
			v = (v + 1) & 4095
		}
		if u > v {
			u, v = v, u
		}
		rawU[i], rawV[i] = u, v
		rawDeg[u]++
		rawDeg[v]++
	}

	uPtr := make([]int, n+1)
	uCur := make([]int, n)
	acc := 0
	for i := 0; i < n; i++ {
		uCur[i] = acc
		acc += rawDeg[i]
		uPtr[i+1] = acc
	}
	uAdj := make([]int, acc)
	for i := 0; i < rawM; i++ {
		u, v := rawU[i], rawV[i]
		uAdj[uCur[u]] = v
		uCur[u]++
		uAdj[uCur[v]] = u
		uCur[v]++
	}

	trueDeg := make([]int, n)
	dedupEnd := make([]int, n)
	for i := 0; i < n; i++ {
		beg, endP := uPtr[i], uPtr[i+1]
		sortSlice(uAdj, beg, endP)
		w := beg
		prev := -1
		for r := beg; r < endP; r++ {
			val := uAdj[r]
			if val != prev {
				uAdj[w] = val
				w++
				prev = val
			}
		}
		dedupEnd[i] = w
		trueDeg[i] = w - beg
	}

	dirDeg := make([]int, n)
	for u := 0; u < n; u++ {
		du := trueDeg[u]
		for r := uPtr[u]; r < dedupEnd[u]; r++ {
			v := uAdj[r]
			dv := trueDeg[v]
			if du < dv || (du == dv && u < v) {
				dirDeg[u]++
			}
		}
	}

	rowPtr := make([]int, n+1)
	dirM := 0
	for i := 0; i < n; i++ {
		dirM += dirDeg[i]
		rowPtr[i+1] = dirM
	}
	colIdx := make([]int, dirM)
	for u := 0; u < n; u++ {
		du := trueDeg[u]
		w := rowPtr[u]
		for r := uPtr[u]; r < dedupEnd[u]; r++ {
			v := uAdj[r]
			dv := trueDeg[v]
			if du < dv || (du == dv && u < v) {
				colIdx[w] = v
				w++
			}
		}
		sortSlice(colIdx, rowPtr[u], w)
	}

	var totalTris, ck int64
	for pass := int64(0); pass < 24; pass++ {
		var tris, h int64
		for u := 0; u < n; u++ {
			uBeg, uEnd := rowPtr[u], rowPtr[u+1]
			for ei := uBeg; ei < uEnd; ei++ {
				v := colIdx[ei]
				p1, p2 := uBeg, rowPtr[v]
				vEnd := rowPtr[v+1]
				for p1 < uEnd && p2 < vEnd {
					a, b := colIdx[p1], colIdx[p2]
					if a == b {
						tris++
						h = (h*33 + int64(a) + int64(u) + pass) % modV
						p1++
						p2++
					} else if a < b {
						p1++
					} else {
						p2++
					}
				}
			}
		}
		totalTris += tris
		ck = (ck*31 + h) % modV
	}
	fmt.Printf("%d\n%d\n", totalTris, ck)
}
