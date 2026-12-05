package main

import "fmt"

func litVar(lit int64) int { return int(lit >> 1) }
func litNeg(lit int64) int64 { return lit ^ 1 }
func litVal(assign []int64, lit int64) int64 {
	v := assign[lit>>1]
	if v == -1 { return -1 }
	if (lit & 1) == 0 { return v }
	return 1 - v
}
func linkWatch(wHead, wNext []int, slot int, lit int64) {
	wNext[slot] = wHead[lit]
	wHead[lit] = slot
}

func solveCNF(nVars int, origLits []int64, origOff, origLen []int, nOrig int) int64 {
	const maxClauses, maxLits = 8192, 65536
	cOff := make([]int, maxClauses)
	cLen := make([]int, maxClauses)
	cW0 := make([]int, maxClauses)
	cW1 := make([]int, maxClauses)
	lits := make([]int64, maxLits)
	wHead := make([]int, nVars*2)
	for i := range wHead { wHead[i] = -1 }
	wNext := make([]int, maxClauses*2)
	for i := range wNext { wNext[i] = -1 }

	nClauses, litTop := 0, 0
	for ci := 0; ci < nOrig; ci++ {
		cl, co := origLen[ci], origOff[ci]
		cOff[ci], cLen[ci] = litTop, cl
		for k := 0; k < cl; k++ { lits[litTop+k] = origLits[co+k] }
		litTop += cl
		if cl >= 2 {
			cW0[ci], cW1[ci] = 0, 1
			linkWatch(wHead, wNext, ci*2, litNeg(lits[cOff[ci]]))
			linkWatch(wHead, wNext, ci*2+1, litNeg(lits[cOff[ci]+1]))
		}
		nClauses++
	}

	assign := make([]int64, nVars)
	level := make([]int, nVars)
	reason := make([]int, nVars)
	act := make([]int64, nVars)
	seen := make([]int, nVars)
	trail := make([]int64, nVars)
	trailLim := make([]int, nVars)
	for i := 0; i < nVars; i++ { assign[i] = -1; reason[i] = -1 }
	for i := 0; i < litTop; i++ { act[litVar(lits[i])]++ }
	learnt := make([]int64, nVars+4)

	trailSz, qhead, curLvl := 0, 0, 0
	var conflicts, actInc int64 = 0, 16

	for ci := 0; ci < nOrig; ci++ {
		if cLen[ci] == 1 {
			lit := lits[cOff[ci]]
			v := litVar(lit)
			want := 1 - (lit & 1)
			if assign[v] == -1 {
				assign[v], level[v], reason[v] = want, 0, ci
				trail[trailSz] = lit; trailSz++
			} else if assign[v] != want {
				return -(conflicts + 1)
			}
		}
	}

	for {
		confl := -1
		for qhead < trailSz && confl == -1 {
			pLit := trail[qhead]
			qhead++
			slot := wHead[pLit]
			wHead[pLit] = -1
			for slot != -1 {
				nxtSlot := wNext[slot]
				c := slot >> 1
				which := slot & 1
				off, cl := cOff[c], cLen[c]
				i0, i1 := cW0[c], cW1[c]
				otherIdx, falseIdx := i0, i1
				if which == 0 { otherIdx, falseIdx = i1, i0 }
				first := lits[off+otherIdx]
				if litVal(assign, first) == 1 {
					linkWatch(wHead, wNext, slot, pLit)
				} else {
					found := -1
					for k := 0; k < cl; k++ {
						if k != otherIdx && k != falseIdx && litVal(assign, lits[off+k]) != 0 {
							found = k; break
						}
					}
					if found != -1 {
						if which == 0 { cW0[c] = found } else { cW1[c] = found }
						linkWatch(wHead, wNext, slot, litNeg(lits[off+found]))
					} else {
						linkWatch(wHead, wNext, slot, pLit)
						if litVal(assign, first) == 0 {
							confl = c
							for rem := nxtSlot; rem != -1; {
								rn := wNext[rem]
								linkWatch(wHead, wNext, rem, pLit)
								rem = rn
							}
							break
						} else {
							v := litVar(first)
							assign[v], level[v], reason[v] = 1-(first&1), curLvl, c
							trail[trailSz] = first; trailSz++
						}
					}
				}
				slot = nxtSlot
			}
		}

		if confl != -1 {
			conflicts++
			if curLvl == 0 { return -(conflicts + 1) }
			for i := 0; i < nVars; i++ { seen[i] = 0 }
			lLen, counter, cCur := 1, 0, confl
			var pLit int64 = -1
			ti := trailSz - 1
			for {
				off, cl := cOff[cCur], cLen[cCur]
				for k := 0; k < cl; k++ {
					ql := lits[off+k]
					qv := litVar(ql)
					if seen[qv] == 0 && level[qv] > 0 && (pLit == -1 || qv != litVar(pLit)) {
						seen[qv] = 1
						act[qv] += actInc
						if level[qv] == curLvl { counter++ } else { learnt[lLen] = ql; lLen++ }
					}
				}
				for seen[litVar(trail[ti])] == 0 { ti-- }
				pLit = trail[ti]; ti--
				pv := litVar(pLit)
				seen[pv] = 0
				counter--
				if counter <= 0 { break }
				cCur = reason[pv]
			}
			learnt[0] = litNeg(pLit)
			btLvl, btIdx := 0, 1
			if lLen > 1 {
				for k := 1; k < lLen; k++ {
					lv := level[litVar(learnt[k])]
					if lv > btLvl { btLvl, btIdx = lv, k }
				}
				learnt[1], learnt[btIdx] = learnt[btIdx], learnt[1]
			}
			for trailSz > trailLim[btLvl] {
				trailSz--
				tv := litVar(trail[trailSz])
				assign[tv], reason[tv] = -1, -1
			}
			curLvl, qhead = btLvl, trailSz
			nc := -1
			if nClauses < maxClauses && litTop+lLen <= maxLits {
				nc = nClauses; nClauses++
				cOff[nc], cLen[nc] = litTop, lLen
				for k := 0; k < lLen; k++ { lits[litTop+k] = learnt[k] }
				litTop += lLen
				if lLen >= 2 {
					cW0[nc], cW1[nc] = 0, 1
					linkWatch(wHead, wNext, nc*2, litNeg(lits[cOff[nc]]))
					linkWatch(wHead, wNext, nc*2+1, litNeg(lits[cOff[nc]+1]))
				}
			}
			aLit := learnt[0]
			av := litVar(aLit)
			assign[av], level[av], reason[av] = 1-(aLit&1), curLvl, nc
			trail[trailSz] = aLit; trailSz++
			actInc += 2
			if actInc > 4096 {
				for i := 0; i < nVars; i++ { act[i] >>= 2 }
				actInc >>= 2
			}
		} else {
			bestV := -1
			var bestA int64 = -1
			for i := 0; i < nVars; i++ {
				if assign[i] == -1 && act[i] > bestA { bestA, bestV = act[i], i }
			}
			if bestV == -1 {
				for ci := 0; ci < nOrig; ci++ {
					co, cl := origOff[ci], origLen[ci]
					satC := false
					for k := 0; k < cl; k++ {
						if litVal(assign, origLits[co+k]) == 1 { satC = true; break }
					}
					if !satC { return -999999 }
				}
				var mHash int64
				for i := 0; i < nVars; i++ { mHash = (mHash*3 + assign[i] + 1) & 65535 }
				return conflicts*65536 + mHash
			}
			trailLim[curLvl] = trailSz
			curLvl++
			dLit := int64(bestV*2 + (bestV & 1))
			assign[bestV], level[bestV], reason[bestV] = 1-(dLit&1), curLvl, -1
			trail[trailSz] = dLit; trailSz++
		}
	}
}

func main() {
	const modV int64 = 1000000007
	origLits := make([]int64, 4096)
	origOff := make([]int, 1024)
	origLen := make([]int, 1024)
	var rng, satCount, ck int64 = 42424242, 0, 0

	for inst := 0; inst < 480; inst++ {
		nVars, nCl, lpos := 0, 0, 0
		if (inst % 3) == 0 {
			const nv = 12
			nVars = nv * 3
			for v := 0; v < nv; v++ {
				origOff[nCl], origLen[nCl] = lpos, 3
				origLits[lpos], origLits[lpos+1], origLits[lpos+2] = int64((v*3)*2), int64((v*3+1)*2), int64((v*3+2)*2)
				lpos += 3; nCl++
			}
			nEdges := 30 + (inst % 14)
			for e := 0; e < nEdges; e++ {
				rng = (rng*1103515245 + 12345) & 2147483647
				u := int(rng % nv)
				rng = (rng*1103515245 + 12345) & 2147483647
				w := int(rng % nv)
				if w == u { w = (w + 1) % nv }
				for c := 0; c < 3; c++ {
					origOff[nCl], origLen[nCl] = lpos, 2
					origLits[lpos], origLits[lpos+1] = int64((u*3+c)*2+1), int64((w*3+c)*2+1)
					lpos += 2; nCl++
				}
			}
		} else {
			nVars = 40
			mCl := 172 + (inst % 25)
			for ci := 0; ci < mCl; ci++ {
				rng = (rng*1103515245 + 12345) & 2147483647
				v0 := int(rng % int64(nVars))
				rng = (rng*1103515245 + 12345) & 2147483647
				v1 := int(rng % int64(nVars))
				if v1 == v0 { v1 = (v1 + 1) % nVars }
				rng = (rng*1103515245 + 12345) & 2147483647
				v2 := int(rng % int64(nVars))
				for v2 == v0 || v2 == v1 { v2 = (v2 + 1) % nVars }
				rng = (rng*1103515245 + 12345) & 2147483647
				s0, s1, s2 := int((rng>>4)&1), int((rng>>5)&1), int((rng>>6)&1)
				origOff[nCl], origLen[nCl] = lpos, 3
				origLits[lpos], origLits[lpos+1], origLits[lpos+2] = int64(v0*2+s0), int64(v1*2+s1), int64(v2*2+s2)
				lpos += 3; nCl++
			}
		}
		res := solveCNF(nVars, origLits, origOff, origLen, nCl)
		if res == -999999 { return }
		if res >= 0 { satCount++; ck = (ck*31 + res) % modV } else { ck = (ck*31 - res) % modV }
	}
	fmt.Printf("%d\n%d\n", satCount, ck)
}
