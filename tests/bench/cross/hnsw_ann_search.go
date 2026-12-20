package main

import "fmt"

func l2Sq(vecs []int64, dim, a, b int) int64 {
	var s int64
	oa := a * dim
	ob := b * dim
	for k := 0; k < dim; k++ {
		d := vecs[oa+k] - vecs[ob+k]
		s += d * d
	}
	return s
}

func l2SqQ(vecs, q []int64, qOff, dim, a int) int64 {
	var s int64
	oa := a * dim
	for k := 0; k < dim; k++ {
		d := vecs[oa+k] - q[qOff+k]
		s += d * d
	}
	return s
}

func searchLayer(
	vecs []int64, dim int, q []int64, qOff int, isVecQ bool, qNode int,
	entry, lvl, ef int, adjDeg, adjList []int64, m0, mMax int,
	vis []int64, visGen int64,
	candID, resID []int, candDist, resDist []int64,
) (int, int64) {
	var d0 int64
	if isVecQ {
		d0 = l2SqQ(vecs, q, qOff, dim, entry)
	} else {
		d0 = l2Sq(vecs, dim, entry, qNode)
	}
	vis[entry] = visGen
	candN := 1
	candID[0] = entry
	candDist[0] = d0
	resN := 1
	resID[0] = entry
	resDist[0] = d0
	var hops int64

	for candN > 0 {
		curID := candID[0]
		curD := candDist[0]
		candN--
		if candN > 0 {
			candID[0] = candID[candN]
			candDist[0] = candDist[candN]
			p := 0
			for {
				lch := p*2 + 1
				if lch >= candN {
					break
				}
				sm := lch
				rch := lch + 1
				if rch < candN {
					if candDist[rch] < candDist[lch] || (candDist[rch] == candDist[lch] && candID[rch] < candID[lch]) {
						sm = rch
					}
				}
				if candDist[p] < candDist[sm] || (candDist[p] == candDist[sm] && candID[p] <= candID[sm]) {
					break
				}
				candID[p], candID[sm] = candID[sm], candID[p]
				candDist[p], candDist[sm] = candDist[sm], candDist[p]
				p = sm
			}
		}

		worstD := resDist[resN-1]
		worstID := resID[resN-1]
		if resN >= ef && (curD > worstD || (curD == worstD && curID > worstID)) {
			break
		}

		var slotOff int
		if lvl == 0 {
			slotOff = curID * m0
		} else {
			slotOff = 2048*m0 + ((lvl-1)*2048+curID)*mMax
		}
		deg := int(adjDeg[lvl*2048+curID])
		for k := 0; k < deg; k++ {
			nb := int(adjList[slotOff+k])
			if vis[nb] != visGen {
				vis[nb] = visGen
				hops++
				var nd int64
				if isVecQ {
					nd = l2SqQ(vecs, q, qOff, dim, nb)
				} else {
					nd = l2Sq(vecs, dim, nb, qNode)
				}
				worstD = resDist[resN-1]
				worstID = resID[resN-1]
				if resN < ef || nd < worstD || (nd == worstD && nb < worstID) {
					cp := candN
					candID[cp] = nb
					candDist[cp] = nd
					candN++
					for cp > 0 {
						par := (cp - 1) / 2
						if candDist[par] < candDist[cp] || (candDist[par] == candDist[cp] && candID[par] <= candID[cp]) {
							break
						}
						candID[par], candID[cp] = candID[cp], candID[par]
						candDist[par], candDist[cp] = candDist[cp], candDist[par]
						cp = par
					}
					pos := resN
					if resN < ef {
						resN++
					} else {
						pos = resN - 1
					}
					for pos > 0 {
						pd := resDist[pos-1]
						pi := resID[pos-1]
						if nd < pd || (nd == pd && nb < pi) {
							resDist[pos] = pd
							resID[pos] = pi
							pos--
						} else {
							break
						}
					}
					resDist[pos] = nd
					resID[pos] = nb
				}
			}
		}
	}
	return resN, hops
}

func main() {
	const (
		modV     int64 = 1000000007
		nNodes         = 2048
		dim            = 16
		mMax           = 8
		m0             = 16
		efConst        = 16
		efSearch       = 24
		nLevels        = 4
		nQueries       = 1600
	)
	var rng int64 = 31415926
	vecs := make([]int64, nNodes*dim)
	for i := range vecs {
		rng = (rng*1103515245 + 12345) & 2147483647
		vecs[i] = (rng & 255) - 128
	}
	nodeLvl := make([]int, nNodes)
	for i := 0; i < nNodes; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		r := (rng >> 8) & 63
		lv := 0
		if r == 0 {
			lv = 3
		} else if r <= 3 {
			lv = 2
		} else if r <= 15 {
			lv = 1
		}
		nodeLvl[i] = lv
	}

	adjDeg := make([]int64, nLevels*nNodes)
	adjList := make([]int64, nNodes*m0+3*nNodes*mMax)
	vis := make([]int64, nNodes)
	var visGen int64
	candID := make([]int, nNodes)
	candDist := make([]int64, nNodes)
	resID := make([]int, nNodes)
	resDist := make([]int64, nNodes)
	dummyQ := make([]int64, dim)

	entry := 0
	maxLvl := nodeLvl[0]
	var totalHops int64

	for u := 1; u < nNodes; u++ {
		ulvl := nodeLvl[u]
		cur := entry
		curD := l2Sq(vecs, dim, cur, u)
		for lv := maxLvl; lv > ulvl; lv-- {
			changed := true
			for changed {
				changed = false
				slotOff := nNodes*m0 + ((lv-1)*nNodes+cur)*mMax
				deg := int(adjDeg[lv*nNodes+cur])
				for k := 0; k < deg; k++ {
					nb := int(adjList[slotOff+k])
					totalHops++
					nd := l2Sq(vecs, dim, nb, u)
					if nd < curD || (nd == curD && nb < cur) {
						curD = nd
						cur = nb
						changed = true
					}
				}
			}
		}
		topL := ulvl
		if maxLvl < topL {
			topL = maxLvl
		}
		for lv := topL; lv >= 0; lv-- {
			visGen++
			resN, hops := searchLayer(
				vecs, dim, dummyQ, 0, false, u, cur, lv, efConst,
				adjDeg, adjList, m0, mMax,
				vis, visGen, candID, resID, candDist, resDist,
			)
			totalHops += hops
			mLim := mMax
			if lv == 0 {
				mLim = m0
			}
			take := resN
			if take > mLim {
				take = mLim
			}
			var uOff int
			if lv == 0 {
				uOff = u * m0
			} else {
				uOff = nNodes*m0 + ((lv-1)*nNodes+u)*mMax
			}
			for k := 0; k < take; k++ {
				nb := resID[k]
				adjList[uOff+k] = int64(nb)
				adjDeg[lv*nNodes+u] = int64(k + 1)

				var nbOff int
				if lv == 0 {
					nbOff = nb * m0
				} else {
					nbOff = nNodes*m0 + ((lv-1)*nNodes+nb)*mMax
				}
				nbDeg := int(adjDeg[lv*nNodes+nb])
				if nbDeg < mLim {
					adjList[nbOff+nbDeg] = int64(u)
					adjDeg[lv*nNodes+nb] = int64(nbDeg + 1)
				} else {
					du := l2Sq(vecs, dim, nb, u)
					worstIdx := -1
					worstVal := du
					for j := 0; j < nbDeg; j++ {
						dj := l2Sq(vecs, dim, nb, int(adjList[nbOff+j]))
						if dj > worstVal {
							worstVal = dj
							worstIdx = j
						}
					}
					if worstIdx >= 0 {
						adjList[nbOff+worstIdx] = int64(u)
					}
				}
			}
			if resN > 0 {
				cur = resID[0]
			}
		}
		if ulvl > maxLvl {
			maxLvl = ulvl
			entry = u
		}
	}

	queries := make([]int64, nQueries*dim)
	for i := range queries {
		rng = (rng*1103515245 + 12345) & 2147483647
		queries[i] = (rng & 255) - 128
	}

	var ck int64
	for qi := 0; qi < nQueries; qi++ {
		qOff := qi * dim
		cur := entry
		curD := l2SqQ(vecs, queries, qOff, dim, cur)
		for lv := maxLvl; lv > 0; lv-- {
			changed := true
			for changed {
				changed = false
				slotOff := nNodes*m0 + ((lv-1)*nNodes+cur)*mMax
				deg := int(adjDeg[lv*nNodes+cur])
				for k := 0; k < deg; k++ {
					nb := int(adjList[slotOff+k])
					totalHops++
					nd := l2SqQ(vecs, queries, qOff, dim, nb)
					if nd < curD || (nd == curD && nb < cur) {
						curD = nd
						cur = nb
						changed = true
					}
				}
			}
		}
		visGen++
		resN, hops := searchLayer(
			vecs, dim, queries, qOff, true, 0, cur, 0, efSearch,
			adjDeg, adjList, m0, mMax,
			vis, visGen, candID, resID, candDist, resDist,
		)
		totalHops += hops
		topK := 8
		if resN < topK {
			topK = resN
		}
		var h int64
		for k := 0; k < topK; k++ {
			h = (h*131 + int64(resID[k])*17 + (resDist[k] & 65535)) % modV
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Printf("%d\n%d\n", totalHops, ck)
}
