package main

import "fmt"

type FlexTree struct {
	dir, wrap                      []int64
	grow, shrink, basis            []int64
	minW, maxW, minH, maxH         []int64
	pad, gap, prefW, prefH         []int64
	firstCh, nextSib               []int
	measW, measH                   []int64
	outX, outY, outW, outH         []int64
}

func newFlexTree(n int) *FlexTree {
	ft := &FlexTree{
		dir: make([]int64, n), wrap: make([]int64, n),
		grow: make([]int64, n), shrink: make([]int64, n), basis: make([]int64, n),
		minW: make([]int64, n), maxW: make([]int64, n), minH: make([]int64, n), maxH: make([]int64, n),
		pad: make([]int64, n), gap: make([]int64, n), prefW: make([]int64, n), prefH: make([]int64, n),
		firstCh: make([]int, n), nextSib: make([]int, n),
		measW: make([]int64, n), measH: make([]int64, n),
		outX: make([]int64, n), outY: make([]int64, n), outW: make([]int64, n), outH: make([]int64, n),
	}
	for i := 0; i < n; i++ {
		ft.shrink[i] = 256
		ft.basis[i] = -1
		ft.maxW[i] = 1000000
		ft.maxH[i] = 1000000
		ft.firstCh[i] = -1
		ft.nextSib[i] = -1
	}
	return ft
}

func clampV(v, lo, hi int64) int64 {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}

func measurePass(ft *FlexTree, postOrder []int) {
	for _, u := range postOrder {
		fc := ft.firstCh[u]
		if fc == -1 {
			ft.measW[u] = clampV(ft.prefW[u], ft.minW[u], ft.maxW[u])
			ft.measH[u] = clampV(ft.prefH[u], ft.minH[u], ft.maxH[u])
		} else {
			isRow := ft.dir[u] == 0
			g := ft.gap[u]
			p2 := ft.pad[u] * 2
			var mainSum, crossMax, cnt int64
			for ch := fc; ch != -1; ch = ft.nextSib[ch] {
				cw, chH := ft.measW[ch], ft.measH[ch]
				if isRow {
					mainSum += cw
					if chH > crossMax {
						crossMax = chH
					}
				} else {
					mainSum += chH
					if cw > crossMax {
						crossMax = cw
					}
				}
				cnt++
			}
			if cnt > 1 {
				mainSum += g * (cnt - 1)
			}
			var rw, rh int64
			if isRow {
				rw, rh = mainSum+p2, crossMax+p2
			} else {
				rw, rh = crossMax+p2, mainSum+p2
			}
			if ft.prefW[u] > 0 {
				rw = ft.prefW[u]
			}
			if ft.prefH[u] > 0 {
				rh = ft.prefH[u]
			}
			ft.measW[u] = clampV(rw, ft.minW[u], ft.maxW[u])
			ft.measH[u] = clampV(rh, ft.minH[u], ft.maxH[u])
		}
	}
}

func layoutPass(ft *FlexTree, preOrder []int, chBuf []int, baseBuf []int64) {
	for _, u := range preOrder {
		fc := ft.firstCh[u]
		if fc == -1 {
			continue
		}
		isRow := ft.dir[u] == 0
		doWrap := ft.wrap[u] == 1
		pad := ft.pad[u]
		g := ft.gap[u]
		innerW := ft.outW[u] - pad*2
		innerH := ft.outH[u] - pad*2
		if innerW < 0 {
			innerW = 0
		}
		if innerH < 0 {
			innerH = 0
		}
		availMain, availCross := innerW, innerH
		if !isRow {
			availMain, availCross = innerH, innerW
		}

		cnt := 0
		for ch := fc; ch != -1; ch = ft.nextSib[ch] {
			chBuf[cnt] = ch
			b := ft.basis[ch]
			if b < 0 {
				if isRow {
					b = ft.measW[ch]
				} else {
					b = ft.measH[ch]
				}
			}
			baseBuf[cnt] = b
			cnt++
		}

		lineStart := 0
		crossCursor := pad
		for lineStart < cnt {
			lineEnd := lineStart + 1
			usedMain := baseBuf[lineStart]
			if doWrap {
				for lineEnd < cnt {
					cand := usedMain + g + baseBuf[lineEnd]
					if cand > availMain {
						break
					}
					usedMain = cand
					lineEnd++
				}
			} else {
				for lineEnd < cnt {
					usedMain += g + baseBuf[lineEnd]
					lineEnd++
				}
			}

			freeSpace := availMain - usedMain
			var sumGrow, sumShrinkW int64
			for k := lineStart; k < lineEnd; k++ {
				cid := chBuf[k]
				sumGrow += ft.grow[cid]
				sumShrinkW += ft.shrink[cid] * baseBuf[k]
			}
			mainCursor := pad
			var lineCross int64
			for k := lineStart; k < lineEnd; k++ {
				cid := chBuf[k]
				sz := baseBuf[k]
				if freeSpace > 0 && sumGrow > 0 && ft.grow[cid] > 0 {
					sz += (freeSpace * ft.grow[cid]) / sumGrow
				} else if freeSpace < 0 && sumShrinkW > 0 && ft.shrink[cid] > 0 {
					sz += (freeSpace * ft.shrink[cid] * baseBuf[k]) / sumShrinkW
					if sz < 0 {
						sz = 0
					}
				}
				var cw, chH int64
				if isRow {
					cw = clampV(sz, ft.minW[cid], ft.maxW[cid])
					rawH := ft.measH[cid]
					if !doWrap && ft.prefH[cid] == 0 {
						rawH = availCross
					}
					chH = clampV(rawH, ft.minH[cid], ft.maxH[cid])
					ft.outX[cid] = ft.outX[u] + mainCursor
					ft.outY[cid] = ft.outY[u] + crossCursor
					mainCursor += cw + g
					if chH > lineCross {
						lineCross = chH
					}
				} else {
					chH = clampV(sz, ft.minH[cid], ft.maxH[cid])
					rawW := ft.measW[cid]
					if !doWrap && ft.prefW[cid] == 0 {
						rawW = availCross
					}
					cw = clampV(rawW, ft.minW[cid], ft.maxW[cid])
					ft.outX[cid] = ft.outX[u] + crossCursor
					ft.outY[cid] = ft.outY[u] + mainCursor
					mainCursor += chH + g
					if cw > lineCross {
						lineCross = cw
					}
				}
				ft.outW[cid], ft.outH[cid] = cw, chH
			}
			crossCursor += lineCross + g
			lineStart = lineEnd
		}
	}
}

func main() {
	const modV int64 = 1000000007
	const n = 1024
	const frames = 480
	ft := newFlexTree(n)
	var rng int64 = 55119933

	lastChild := make([]int, n)
	for i := 0; i < n; i++ {
		lastChild[i] = -1
	}
	for i := 1; i < n; i++ {
		p := (i - 1) / 5
		if ft.firstCh[p] == -1 {
			ft.firstCh[p] = i
		} else {
			ft.nextSib[lastChild[p]] = i
		}
		lastChild[p] = i
	}
	for i := 0; i < n; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		ft.dir[i] = rng & 1
		if (i % 7) == 0 {
			ft.wrap[i] = 1
		}
		ft.grow[i] = ((rng >> 2) & 3) * 128
		ft.shrink[i] = 128 + ((rng >> 4) & 3)*64
		if (rng & 7) == 0 {
			ft.basis[i] = (20 + ((rng >> 8) % 80)) * 256
		}
		ft.pad[i] = int64(2+(i&3)*2) * 256
		ft.gap[i] = int64(2+((i>>2)&3)) * 256
		ft.minW[i], ft.minH[i] = 8*256, 8*256
		ft.maxW[i], ft.maxH[i] = 2000*256, 2000*256
		if ft.firstCh[i] == -1 {
			ft.prefW[i] = (24 + ((rng >> 6) % 96)) * 256
			ft.prefH[i] = (16 + ((rng >> 10) % 48)) * 256
		}
	}

	preOrder := make([]int, 0, n)
	q := []int{0}
	for qi := 0; qi < len(q); qi++ {
		u := q[qi]
		preOrder = append(preOrder, u)
		for ch := ft.firstCh[u]; ch != -1; ch = ft.nextSib[ch] {
			q = append(q, ch)
		}
	}
	postOrder := make([]int, n)
	for i := 0; i < n; i++ {
		postOrder[i] = preOrder[n-1-i]
	}

	chBuf := make([]int, 32)
	baseBuf := make([]int64, 32)
	var totalLaidOut, ck int64
	for fr := 0; fr < frames; fr++ {
		ft.outX[0], ft.outY[0] = 0, 0
		ft.outW[0] = int64(800+(fr%60)*12) * 256
		ft.outH[0] = int64(600+(fr%40)*8) * 256
		for k := 0; k < 32; k++ {
			lid := 256 + ((fr*29 + k*23) % (n - 256))
			if ft.firstCh[lid] == -1 {
				ft.prefW[lid] = int64(20+((fr+k*7)%100)) * 256
			}
		}
		measurePass(ft, postOrder)
		layoutPass(ft, preOrder, chBuf, baseBuf)
		totalLaidOut += n
		var h int64
		for i := 0; i < n; i++ {
			h = (h*33 + (ft.outX[i] >> 8) + (ft.outY[i]>>8)*3 + (ft.outW[i]>>8)*7 + (ft.outH[i]>>8)*11) % modV
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Println(totalLaidOut)
	fmt.Println(ck)
}
