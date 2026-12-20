package main

import "fmt"

func main() {
	const (
		modV int64 = 1000000007
		n          = 8192
		m          = 65536
		infD int64 = 1000000000000
	)
	uArr := make([]int, m)
	vArr := make([]int, m)
	wArr := make([]int64, m)
	deg := make([]int, n)

	var rng int64 = 55667788
	for i := 0; i < m; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		u := int((rng >> 8) & 8191)
		rng = (rng*1103515245 + 12345) & 2147483647
		v := int((rng >> 8) & 8191)
		if v == u {
			v = (v + 1) & 8191
		}
		rng = (rng*1103515245 + 12345) & 2147483647
		w := 1 + ((rng >> 8) & 255)
		uArr[i], vArr[i], wArr[i] = u, v, w
		deg[u]++
	}

	rowPtr := make([]int, n+1)
	curPos := make([]int, n)
	accP := 0
	for i := 0; i < n; i++ {
		curPos[i] = accP
		accP += deg[i]
		rowPtr[i+1] = accP
	}
	colIdx := make([]int, m)
	colW := make([]int64, m)
	for i := 0; i < m; i++ {
		u := uArr[i]
		p := curPos[u]
		colIdx[p] = vArr[i]
		colW[p] = wArr[i]
		curPos[u] = p + 1
	}

	dist := make([]int64, n)
	heapD := make([]int64, m+n)
	heapV := make([]int, m+n)

	var totalSettled, ck int64
	for sIdx := 0; sIdx < 16; sIdx++ {
		src := (sIdx*509 + 17) & 8191
		for i := 0; i < n; i++ {
			dist[i] = infD
		}
		dist[src] = 0
		hsize := 1
		heapD[0] = 0
		heapV[0] = src

		for hsize > 0 {
			d := heapD[0]
			u := heapV[0]
			hsize--
			if hsize > 0 {
				heapD[0] = heapD[hsize]
				heapV[0] = heapV[hsize]
				p := 0
				for {
					lch := p*2 + 1
					if lch >= hsize {
						break
					}
					sm := lch
					rch := lch + 1
					if rch < hsize {
						if heapD[rch] < heapD[lch] || (heapD[rch] == heapD[lch] && heapV[rch] < heapV[lch]) {
							sm = rch
						}
					}
					if heapD[p] < heapD[sm] || (heapD[p] == heapD[sm] && heapV[p] <= heapV[sm]) {
						break
					}
					heapD[p], heapD[sm] = heapD[sm], heapD[p]
					heapV[p], heapV[sm] = heapV[sm], heapV[p]
					p = sm
				}
			}
			if d == dist[u] {
				totalSettled++
				for e := rowPtr[u]; e < rowPtr[u+1]; e++ {
					v := colIdx[e]
					nd := d + colW[e]
					if nd < dist[v] {
						dist[v] = nd
						cp := hsize
						heapD[cp] = nd
						heapV[cp] = v
						hsize++
						for cp > 0 {
							par := (cp - 1) / 2
							if heapD[par] < heapD[cp] || (heapD[par] == heapD[cp] && heapV[par] <= heapV[cp]) {
								break
							}
							heapD[par], heapD[cp] = heapD[cp], heapD[par]
							heapV[par], heapV[cp] = heapV[cp], heapV[par]
							cp = par
						}
					}
				}
			}
		}

		var h int64
		for i := 0; i < n; i++ {
			if dist[i] < infD {
				h = (h*131 + dist[i]) % modV
			}
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Printf("%d\n%d\n", totalSettled, ck)
}
