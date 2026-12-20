package main

import "fmt"

func heapLess(evT, evID []int64, i, j int) bool {
	if evT[i] != evT[j] {
		return evT[i] < evT[j]
	}
	return evID[i] < evID[j]
}

func main() {
	const modV int64 = 1000000007
	const nNodes = 32
	const nPkts = 65000
	const maxEv = 65536

	linkFree := make([]int64, nNodes*4)
	evT := make([]int64, maxEv)
	evID := make([]int64, maxEv)
	evNode := make([]int, maxEv)
	evDst := make([]int, maxEv)
	evHops := make([]int, maxEv)
	hsz := 0

	push := func(t, id int64, nd, dst, hops int) {
		idx := hsz
		evT[idx], evID[idx], evNode[idx], evDst[idx], evHops[idx] = t, id, nd, dst, hops
		hsz++
		for idx > 0 {
			par := (idx - 1) / 2
			if !heapLess(evT, evID, idx, par) {
				break
			}
			evT[par], evT[idx] = evT[idx], evT[par]
			evID[par], evID[idx] = evID[idx], evID[par]
			evNode[par], evNode[idx] = evNode[idx], evNode[par]
			evDst[par], evDst[idx] = evDst[idx], evDst[par]
			evHops[par], evHops[idx] = evHops[idx], evHops[par]
			idx = par
		}
	}

	var rng int64 = 123987456
	for i := 0; i < 32; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		dst := (i + 5 + int(rng%27)) & 31
		push(int64(i*7)+(rng&15), int64(i), i, dst, 0)
	}

	var nextPID int64 = 32
	var delivered, totalHops, ck int64

	for hsz > 0 {
		now, id, cur, dst, hops := evT[0], evID[0], evNode[0], evDst[0], evHops[0]
		hsz--
		if hsz > 0 {
			evT[0], evID[0], evNode[0], evDst[0], evHops[0] = evT[hsz], evID[hsz], evNode[hsz], evDst[hsz], evHops[hsz]
			p := 0
			for {
				lch := p*2 + 1
				if lch >= hsz {
					break
				}
				sm := lch
				rch := lch + 1
				if rch < hsz && heapLess(evT, evID, rch, lch) {
					sm = rch
				}
				if !heapLess(evT, evID, sm, p) {
					break
				}
				evT[p], evT[sm] = evT[sm], evT[p]
				evID[p], evID[sm] = evID[sm], evID[p]
				evNode[p], evNode[sm] = evNode[sm], evNode[p]
				evDst[p], evDst[sm] = evDst[sm], evDst[p]
				evHops[p], evHops[sm] = evHops[sm], evHops[p]
				p = sm
			}
		}

		if hops == 0 && nextPID < nPkts {
			rng = (rng*1103515245 + 12345) & 2147483647
			ndst := (cur + 3 + int(rng%29)) & 31
			dt := 8 + ((rng >> 8) & 15)
			push(now+dt, nextPID, cur, ndst, 0)
			nextPID++
		}

		if cur == dst {
			delivered++
			totalHops += int64(hops)
			ck = (ck*31 + id + int64(hops)*17 + (now & 4095)) % modV
		} else {
			cr, cc, dr, dc := cur>>3, cur&7, dst>>3, dst&7
			var dir, nxt int
			if cc < dc {
				dir, nxt = 3, cur+1
			} else if cc > dc {
				dir, nxt = 2, cur-1
			} else if cr < dr {
				dir, nxt = 1, cur+8
			} else {
				dir, nxt = 0, cur-8
			}
			lidx := cur*4 + dir
			txStart := now
			if linkFree[lidx] > txStart {
				txStart = linkFree[lidx]
			}
			txDone := txStart + 3 + (id & 3)
			linkFree[lidx] = txDone
			push(txDone+5, id, nxt, dst, hops+1)
		}
	}
	fmt.Println(delivered)
	fmt.Println((ck*13 + totalHops) % modV)
}
