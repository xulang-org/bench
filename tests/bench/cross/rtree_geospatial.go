package main

import "fmt"

type RTree struct {
	isLeaf   []int
	count    []int
	parent   []int
	x1, y1   []int64
	x2, y2   []int64
	children []int
	nNodes   int
	root     int
}

func newRTree(maxNodes int) *RTree {
	rt := &RTree{
		isLeaf:   make([]int, maxNodes),
		count:    make([]int, maxNodes),
		parent:   make([]int, maxNodes),
		x1:       make([]int64, maxNodes),
		y1:       make([]int64, maxNodes),
		x2:       make([]int64, maxNodes),
		y2:       make([]int64, maxNodes),
		children: make([]int, maxNodes*16),
		nNodes:   1,
		root:     0,
	}
	for i := 0; i < maxNodes; i++ {
		rt.parent[i] = -1
	}
	for i := 0; i < maxNodes*16; i++ {
		rt.children[i] = -1
	}
	rt.isLeaf[0] = 1
	return rt
}

func rectArea(ax1, ay1, ax2, ay2 int64) int64 {
	return (ax2 - ax1) * (ay2 - ay1)
}

func (rt *RTree) recomputeBbox(node int, bx1, by1, bx2, by2 []int64) {
	cnt := rt.count[node]
	if cnt == 0 {
		return
	}
	off := node * 16
	isLf := rt.isLeaf[node]
	var mx1, my1 int64 = 2000000000, 2000000000
	var mx2, my2 int64 = -2000000000, -2000000000
	for i := 0; i < cnt; i++ {
		cid := rt.children[off+i]
		var cx1, cy1, cx2, cy2 int64
		if isLf == 1 {
			cx1, cy1, cx2, cy2 = bx1[cid], by1[cid], bx2[cid], by2[cid]
		} else {
			cx1, cy1, cx2, cy2 = rt.x1[cid], rt.y1[cid], rt.x2[cid], rt.y2[cid]
		}
		if cx1 < mx1 {
			mx1 = cx1
		}
		if cy1 < my1 {
			my1 = cy1
		}
		if cx2 > mx2 {
			mx2 = cx2
		}
		if cy2 > my2 {
			my2 = cy2
		}
	}
	rt.x1[node], rt.y1[node], rt.x2[node], rt.y2[node] = mx1, my1, mx2, my2
}

func (rt *RTree) splitNode(node, extraChild int, bx1, by1, bx2, by2 []int64, tmpC []int, tmpX1, tmpY1, tmpX2, tmpY2 []int64, used []bool) int {
	isLf := rt.isLeaf[node]
	off := node * 16
	for i := 0; i < 16; i++ {
		cid := rt.children[off+i]
		tmpC[i] = cid
		if isLf == 1 {
			tmpX1[i], tmpY1[i], tmpX2[i], tmpY2[i] = bx1[cid], by1[cid], bx2[cid], by2[cid]
		} else {
			tmpX1[i], tmpY1[i], tmpX2[i], tmpY2[i] = rt.x1[cid], rt.y1[cid], rt.x2[cid], rt.y2[cid]
		}
		used[i] = false
	}
	tmpC[16] = extraChild
	if isLf == 1 {
		tmpX1[16], tmpY1[16], tmpX2[16], tmpY2[16] = bx1[extraChild], by1[extraChild], bx2[extraChild], by2[extraChild]
	} else {
		tmpX1[16], tmpY1[16], tmpX2[16], tmpY2[16] = rt.x1[extraChild], rt.y1[extraChild], rt.x2[extraChild], rt.y2[extraChild]
	}
	used[16] = false

	s1, s2 := 0, 1
	var worstWaste int64 = -1000000000000
	for i := 0; i < 17; i++ {
		ai := rectArea(tmpX1[i], tmpY1[i], tmpX2[i], tmpY2[i])
		for j := i + 1; j < 17; j++ {
			ux1 := tmpX1[i]
			if tmpX1[j] < ux1 {
				ux1 = tmpX1[j]
			}
			uy1 := tmpY1[i]
			if tmpY1[j] < uy1 {
				uy1 = tmpY1[j]
			}
			ux2 := tmpX2[i]
			if tmpX2[j] > ux2 {
				ux2 = tmpX2[j]
			}
			uy2 := tmpY2[i]
			if tmpY2[j] > uy2 {
				uy2 = tmpY2[j]
			}
			aj := rectArea(tmpX1[j], tmpY1[j], tmpX2[j], tmpY2[j])
			waste := rectArea(ux1, uy1, ux2, uy2) - ai - aj
			if waste > worstWaste {
				worstWaste, s1, s2 = waste, i, j
			}
		}
	}

	newNode := rt.nNodes
	rt.nNodes++
	rt.isLeaf[newNode] = isLf
	rt.parent[newNode] = rt.parent[node]

	used[s1], used[s2] = true, true
	rt.children[off] = tmpC[s1]
	rt.count[node] = 1
	g1x1, g1y1, g1x2, g1y2 := tmpX1[s1], tmpY1[s1], tmpX2[s1], tmpY2[s1]

	noff := newNode * 16
	rt.children[noff] = tmpC[s2]
	rt.count[newNode] = 1
	g2x1, g2y1, g2x2, g2y2 := tmpX1[s2], tmpY1[s2], tmpX2[s2], tmpY2[s2]

	if isLf == 0 {
		rt.parent[tmpC[s1]] = node
		rt.parent[tmpC[s2]] = newNode
	}

	rem := 15
	for rem > 0 {
		c1, c2 := rt.count[node], rt.count[newNode]
		if c1+rem == 4 {
			for i := 0; i < 17; i++ {
				if !used[i] {
					rt.children[off+rt.count[node]] = tmpC[i]
					if isLf == 0 {
						rt.parent[tmpC[i]] = node
					}
					rt.count[node]++
					used[i] = true
				}
			}
			break
		}
		if c2+rem == 4 {
			for i := 0; i < 17; i++ {
				if !used[i] {
					rt.children[noff+rt.count[newNode]] = tmpC[i]
					if isLf == 0 {
						rt.parent[tmpC[i]] = newNode
					}
					rt.count[newNode]++
					used[i] = true
				}
			}
			break
		}
		a1 := rectArea(g1x1, g1y1, g1x2, g1y2)
		a2 := rectArea(g2x1, g2y1, g2x2, g2y2)
		bestI := -1
		var bestDiff int64 = -1
		bestGrp := 1
		for i := 0; i < 17; i++ {
			if used[i] {
				continue
			}
			nx1, ny1, nx2, ny2 := g1x1, g1y1, g1x2, g1y2
			if tmpX1[i] < nx1 {
				nx1 = tmpX1[i]
			}
			if tmpY1[i] < ny1 {
				ny1 = tmpY1[i]
			}
			if tmpX2[i] > nx2 {
				nx2 = tmpX2[i]
			}
			if tmpY2[i] > ny2 {
				ny2 = tmpY2[i]
			}
			d1 := rectArea(nx1, ny1, nx2, ny2) - a1

			mx1, my1, mx2, my2 := g2x1, g2y1, g2x2, g2y2
			if tmpX1[i] < mx1 {
				mx1 = tmpX1[i]
			}
			if tmpY1[i] < my1 {
				my1 = tmpY1[i]
			}
			if tmpX2[i] > mx2 {
				mx2 = tmpX2[i]
			}
			if tmpY2[i] > my2 {
				my2 = tmpY2[i]
			}
			d2 := rectArea(mx1, my1, mx2, my2) - a2

			diff := d1 - d2
			if diff < 0 {
				diff = -diff
			}
			if diff > bestDiff {
				bestDiff = diff
				bestI = i
				if d1 < d2 || (d1 == d2 && (a1 < a2 || (a1 == a2 && c1 <= c2))) {
					bestGrp = 1
				} else {
					bestGrp = 2
				}
			}
		}
		used[bestI] = true
		rem--
		if bestGrp == 1 {
			rt.children[off+rt.count[node]] = tmpC[bestI]
			if isLf == 0 {
				rt.parent[tmpC[bestI]] = node
			}
			rt.count[node]++
			if tmpX1[bestI] < g1x1 {
				g1x1 = tmpX1[bestI]
			}
			if tmpY1[bestI] < g1y1 {
				g1y1 = tmpY1[bestI]
			}
			if tmpX2[bestI] > g1x2 {
				g1x2 = tmpX2[bestI]
			}
			if tmpY2[bestI] > g1y2 {
				g1y2 = tmpY2[bestI]
			}
		} else {
			rt.children[noff+rt.count[newNode]] = tmpC[bestI]
			if isLf == 0 {
				rt.parent[tmpC[bestI]] = newNode
			}
			rt.count[newNode]++
			if tmpX1[bestI] < g2x1 {
				g2x1 = tmpX1[bestI]
			}
			if tmpY1[bestI] < g2y1 {
				g2y1 = tmpY1[bestI]
			}
			if tmpX2[bestI] > g2x2 {
				g2x2 = tmpX2[bestI]
			}
			if tmpY2[bestI] > g2y2 {
				g2y2 = tmpY2[bestI]
			}
		}
	}
	rt.recomputeBbox(node, bx1, by1, bx2, by2)
	rt.recomputeBbox(newNode, bx1, by1, bx2, by2)
	return newNode
}

func boxDistSq(px, py, ax1, ay1, ax2, ay2 int64) int64 {
	var dx, dy int64
	if px < ax1 {
		dx = ax1 - px
	} else if px > ax2 {
		dx = px - ax2
	}
	if py < ay1 {
		dy = ay1 - py
	} else if py > ay2 {
		dy = py - ay2
	}
	return dx*dx + dy*dy
}

func main() {
	const modV int64 = 1000000007
	const nBoxes = 10000
	const maxNodes = 4096

	bx1 := make([]int64, nBoxes)
	by1 := make([]int64, nBoxes)
	bx2 := make([]int64, nBoxes)
	by2 := make([]int64, nBoxes)
	var rng int64 = 33445566
	for i := 0; i < nBoxes; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		x := rng % 100000
		rng = (rng*1103515245 + 12345) & 2147483647
		y := rng % 100000
		rng = (rng*1103515245 + 12345) & 2147483647
		w := 10 + (rng % 400)
		rng = (rng*1103515245 + 12345) & 2147483647
		h := 10 + (rng % 400)
		bx1[i], by1[i], bx2[i], by2[i] = x, y, x+w, y+h
	}

	rt := newRTree(maxNodes)
	tmpC := make([]int, 17)
	tmpX1, tmpY1, tmpX2, tmpY2 := make([]int64, 17), make([]int64, 17), make([]int64, 17), make([]int64, 17)
	used := make([]bool, 17)

	for bi := 0; bi < nBoxes; bi++ {
		rx1, ry1, rx2, ry2 := bx1[bi], by1[bi], bx2[bi], by2[bi]
		cur := rt.root
		for rt.isLeaf[cur] == 0 {
			cnt := rt.count[cur]
			off := cur * 16
			bestC := rt.children[off]
			var bestEnl int64 = 9000000000000000
			var bestArea int64 = 9000000000000000
			for k := 0; k < cnt; k++ {
				ch := rt.children[off+k]
				ca := rectArea(rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch])
				ux1, uy1, ux2, uy2 := rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch]
				if rx1 < ux1 {
					ux1 = rx1
				}
				if ry1 < uy1 {
					uy1 = ry1
				}
				if rx2 > ux2 {
					ux2 = rx2
				}
				if ry2 > uy2 {
					uy2 = ry2
				}
				enl := rectArea(ux1, uy1, ux2, uy2) - ca
				if enl < bestEnl || (enl == bestEnl && ca < bestArea) {
					bestEnl, bestArea, bestC = enl, ca, ch
				}
			}
			cur = bestC
		}

		insNode, insItem := cur, bi
		for {
			cnt := rt.count[insNode]
			if cnt < 16 {
				rt.children[insNode*16+cnt] = insItem
				if rt.isLeaf[insNode] == 0 {
					rt.parent[insItem] = insNode
				}
				rt.count[insNode] = cnt + 1
				rt.recomputeBbox(insNode, bx1, by1, bx2, by2)
				break
			}
			sib := rt.splitNode(insNode, insItem, bx1, by1, bx2, by2, tmpC, tmpX1, tmpY1, tmpX2, tmpY2, used)
			par := rt.parent[insNode]
			if par == -1 {
				newRoot := rt.nNodes
				rt.nNodes++
				rt.isLeaf[newRoot] = 0
				rt.count[newRoot] = 2
				rt.parent[newRoot] = -1
				rt.children[newRoot*16] = insNode
				rt.children[newRoot*16+1] = sib
				rt.parent[insNode] = newRoot
				rt.parent[sib] = newRoot
				rt.recomputeBbox(newRoot, bx1, by1, bx2, by2)
				rt.root = newRoot
				break
			}
			rt.recomputeBbox(par, bx1, by1, bx2, by2)
			insNode, insItem = par, sib
		}
		for anc := rt.parent[cur]; anc != -1; anc = rt.parent[anc] {
			rt.recomputeBbox(anc, bx1, by1, bx2, by2)
		}
	}

	stk := make([]int, 2048)
	var totalHits, ck int64
	for qi := 0; qi < 6000; qi++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		qx1 := rng % 99000
		rng = (rng*1103515245 + 12345) & 2147483647
		qy1 := rng % 99000
		qx2 := qx1 + 1200 + ((rng >> 8) % 800)
		qy2 := qy1 + 1200 + ((rng >> 12) % 800)

		sp := 1
		stk[0] = rt.root
		var hits, h int64
		for sp > 0 {
			sp--
			nd := stk[sp]
			cnt := rt.count[nd]
			off := nd * 16
			if rt.isLeaf[nd] == 1 {
				for k := 0; k < cnt; k++ {
					cid := rt.children[off+k]
					if bx1[cid] <= qx2 && bx2[cid] >= qx1 && by1[cid] <= qy2 && by2[cid] >= qy1 {
						hits++
						h = (h + int64(cid) + 1) % modV
					}
				}
			} else {
				for k := 0; k < cnt; k++ {
					ch := rt.children[off+k]
					if rt.x1[ch] <= qx2 && rt.x2[ch] >= qx1 && rt.y1[ch] <= qy2 && rt.y2[ch] >= qy1 {
						stk[sp] = ch
						sp++
					}
				}
			}
		}
		totalHits += hits
		ck = (ck*31 + hits*13 + h) % modV
	}

	pqD := make([]int64, 4096)
	pqID := make([]int, 4096)
	pqLeaf := make([]int, 4096)
	for qi := 0; qi < 3000; qi++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		px := rng % 100000
		rng = (rng*1103515245 + 12345) & 2147483647
		py := rng % 100000

		hsz := 1
		pqD[0] = boxDistSq(px, py, rt.x1[rt.root], rt.y1[rt.root], rt.x2[rt.root], rt.y2[rt.root])
		pqID[0] = rt.root
		pqLeaf[0] = 0
		foundK := 0
		for hsz > 0 && foundK < 4 {
			cd, cid, citem := pqD[0], pqID[0], pqLeaf[0]
			hsz--
			if hsz > 0 {
				pqD[0], pqID[0], pqLeaf[0] = pqD[hsz], pqID[hsz], pqLeaf[hsz]
				p := 0
				for {
					lch := p*2 + 1
					if lch >= hsz {
						break
					}
					sm := lch
					rch := lch + 1
					if rch < hsz && (pqD[rch] < pqD[lch] || (pqD[rch] == pqD[lch] && (pqLeaf[rch] > pqLeaf[lch] || (pqLeaf[rch] == pqLeaf[lch] && pqID[rch] < pqID[lch])))) {
						sm = rch
					}
					if pqD[p] < pqD[sm] || (pqD[p] == pqD[sm] && (pqLeaf[p] > pqLeaf[sm] || (pqLeaf[p] == pqLeaf[sm] && pqID[p] <= pqID[sm]))) {
						break
					}
					pqD[p], pqD[sm] = pqD[sm], pqD[p]
					pqID[p], pqID[sm] = pqID[sm], pqID[p]
					pqLeaf[p], pqLeaf[sm] = pqLeaf[sm], pqLeaf[p]
					p = sm
				}
			}
			if citem == 1 {
				foundK++
				totalHits++
				ck = (ck*31 + int64(cid) + (cd & 65535)) % modV
			} else {
				cnt := rt.count[cid]
				off := cid * 16
				isLf := rt.isLeaf[cid]
				for k := 0; k < cnt; k++ {
					ch := rt.children[off+k]
					var nd int64
					if isLf == 1 {
						nd = boxDistSq(px, py, bx1[ch], by1[ch], bx2[ch], by2[ch])
					} else {
						nd = boxDistSq(px, py, rt.x1[ch], rt.y1[ch], rt.x2[ch], rt.y2[ch])
					}
					cp := hsz
					pqD[cp], pqID[cp], pqLeaf[cp] = nd, ch, isLf
					hsz++
					for cp > 0 {
						par := (cp - 1) / 2
						if pqD[par] < pqD[cp] || (pqD[par] == pqD[cp] && (pqLeaf[par] > pqLeaf[cp] || (pqLeaf[par] == pqLeaf[cp] && pqID[par] <= pqID[cp]))) {
							break
						}
						pqD[par], pqD[cp] = pqD[cp], pqD[par]
						pqID[par], pqID[cp] = pqID[cp], pqID[par]
						pqLeaf[par], pqLeaf[cp] = pqLeaf[cp], pqLeaf[par]
						cp = par
					}
				}
			}
		}
	}
	fmt.Println(totalHits)
	fmt.Println(ck)
}
