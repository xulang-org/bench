package main

import (
	"fmt"
	"math"
)

func main() {
	const (
		n     = 8192
		m     = 98304
		iters = 150
		damp  = 0.85
	)
	uArr := make([]int, m)
	vArr := make([]int, m)
	outDeg := make([]int, n)
	inDeg := make([]int, n)

	var rng int64 = 123456789
	for i := 0; i < m; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		var u int
		if (rng & 3) == 0 {
			rng = (rng*1103515245 + 12345) & 2147483647
			u = int(rng & 255)
		} else {
			u = int((rng >> 8) & 8191)
		}
		rng = (rng*1103515245 + 12345) & 2147483647
		v := int((rng >> 8) & 8191)
		if v == u {
			v = (v + 1) & 8191
		}
		uArr[i] = u
		vArr[i] = v
		outDeg[u]++
		inDeg[v]++
	}

	rowPtr := make([]int, n+1)
	curPos := make([]int, n)
	accP := 0
	for i := 0; i < n; i++ {
		curPos[i] = accP
		accP += inDeg[i]
		rowPtr[i+1] = accP
	}
	colIdx := make([]int, m)
	for i := 0; i < m; i++ {
		v := vArr[i]
		p := curPos[v]
		colIdx[p] = uArr[i]
		curPos[v] = p + 1
	}

	var dangling []int
	for i := 0; i < n; i++ {
		if outDeg[i] == 0 {
			dangling = append(dangling, i)
		}
	}

	invN := 1.0 / float64(n)
	baseScore := (1.0 - damp) * invN
	scores := make([]float64, n)
	nextScores := make([]float64, n)
	contrib := make([]float64, n)
	for i := 0; i < n; i++ {
		scores[i] = invN
	}

	lastL1 := 0.0
	for it := 0; it < iters; it++ {
		dsum := 0.0
		for _, di := range dangling {
			dsum += scores[di]
		}
		dTerm := baseScore + damp*dsum*invN
		for i := 0; i < n; i++ {
			od := outDeg[i]
			if od > 0 {
				contrib[i] = scores[i] / float64(od)
			} else {
				contrib[i] = 0.0
			}
		}
		l1 := 0.0
		for v := 0; v < n; v++ {
			sum := 0.0
			beg, endP := rowPtr[v], rowPtr[v+1]
			for e := beg; e < endP; e++ {
				sum += contrib[colIdx[e]]
			}
			ns := dTerm + damp*sum
			nextScores[v] = ns
			l1 += math.Abs(ns - scores[v])
		}
		copy(scores, nextScores)
		lastL1 = l1
	}

	topID := 0
	topVal := scores[0]
	topSum := 0.0
	for i := 0; i < n; i++ {
		if scores[i] > topVal {
			topVal = scores[i]
			topID = i
		}
		if (i & 31) == 0 {
			topSum += scores[i]
		}
	}
	scaled := lastL1*10000000.0 + topSum*10000000.0 + topVal*10000000.0
	fmt.Printf("%d\n%d\n", topID, int64(math.Floor(scaled+0.5)))
}
