package main

import "fmt"

type HavlakCFG struct {
	outHead, outTo, outNext []int
	outCnt                  int
	inHead, inFrom, inNext  []int
	inCnt                   int
	nNodes                  int
}

func newCFG(maxN, maxE int) *HavlakCFG {
	c := &HavlakCFG{
		outHead: make([]int, maxN), outTo: make([]int, maxE), outNext: make([]int, maxE),
		inHead: make([]int, maxN), inFrom: make([]int, maxE), inNext: make([]int, maxE),
	}
	for i := 0; i < maxN; i++ { c.outHead[i], c.inHead[i] = -1, -1 }
	for i := 0; i < maxE; i++ { c.outNext[i], c.inNext[i] = -1, -1 }
	return c
}

func (c *HavlakCFG) addEdge(u, v int) {
	oe := c.outCnt; c.outCnt++
	c.outTo[oe] = v; c.outNext[oe] = c.outHead[u]; c.outHead[u] = oe
	ie := c.inCnt; c.inCnt++
	c.inFrom[ie] = u; c.inNext[ie] = c.inHead[v]; c.inHead[v] = ie
	if u+1 > c.nNodes { c.nNodes = u + 1 }
	if v+1 > c.nNodes { c.nNodes = v + 1 }
}

func (c *HavlakCFG) buildDiamond(start int) int {
	c.addEdge(start, start+1); c.addEdge(start, start+2)
	c.addEdge(start+1, start+3); c.addEdge(start+2, start+3)
	return start + 3
}
func (c *HavlakCFG) buildStraight(start, n int) int {
	for i := 0; i < n; i++ { c.addEdge(start+i, start+i+1) }
	return start + n
}
func (c *HavlakCFG) buildBaseLoop(fromN int) int {
	header := c.buildStraight(fromN, 1)
	d1 := c.buildDiamond(header)
	d11 := c.buildStraight(d1, 1)
	d2 := c.buildDiamond(d11)
	footer := c.buildStraight(d2, 1)
	c.addEdge(d2, d11); c.addEdge(d1, header); c.addEdge(footer, fromN)
	return c.buildStraight(footer, 1)
}

func ufFind(uf []int, x int) int {
	r := x
	for uf[r] != r { r = uf[r] }
	c := x
	for c != r { uf[c], c = r, uf[c] }
	return r
}

func main() {
	const modV int64 = 1000000007
	const maxN, maxE = 2048, 8192
	cfg := newCFG(maxN, maxE)
	cfg.addEdge(0, 2)
	for par := 0; par < 8; par++ {
		cur := 2
		for i := 0; i < 6; i++ { cur = cfg.buildBaseLoop(cur) }
		ns := cfg.nNodes
		cfg.addEdge(cur, ns)
		d := cfg.buildDiamond(ns)
		cfg.addEdge(d, 3)
	}
	cfg.addEdge(cfg.nNodes-1, 1)

	n := cfg.nNodes
	number := make([]int, n)
	nodesByDFS := make([]int, n)
	lastDFS := make([]int, n)
	header := make([]int, n)
	nodeType := make([]int, n)
	uf := make([]int, n)
	dfsStkNode := make([]int, n)
	dfsStkEdge := make([]int, n)
	work := make([]int, n)
	poolMark := make([]int, n)
	bpHead := make([]int, n)
	nbpHead := make([]int, n)
	bpVal := make([]int, maxE)
	bpNext := make([]int, maxE)
	nbpVal := make([]int, maxE)
	nbpNext := make([]int, maxE)

	var totalLoops, ck int64
	for rep := 0; rep < 500; rep++ {
		for i := 0; i < n; i++ {
			number[i], lastDFS[i], header[i], nodeType[i], uf[i] = -1, -1, 0, 1, i
			bpHead[i], nbpHead[i], poolMark[i] = -1, -1, 0
		}
		nodeType[0] = 0
		number[0] = 0
		nodesByDFS[0] = 0
		dfsCnt := 1
		dfsStkNode[0], dfsStkEdge[0] = 0, cfg.outHead[0]
		sp := 1
		for sp > 0 {
			u := dfsStkNode[sp-1]
			e := dfsStkEdge[sp-1]
			if e != -1 {
				dfsStkEdge[sp-1] = cfg.outNext[e]
				v := cfg.outTo[e]
				if number[v] == -1 {
					number[v] = dfsCnt
					nodesByDFS[dfsCnt] = v
					dfsCnt++
					dfsStkNode[sp] = v
					dfsStkEdge[sp] = cfg.outHead[v]
					sp++
				}
			} else {
				lastDFS[u] = dfsCnt - 1
				sp--
			}
		}

		bpCnt, nbpCnt := 0, 0
		for wDFS := 0; wDFS < dfsCnt; wDFS++ {
			w := nodesByDFS[wDFS]
			ie := cfg.inHead[w]
			for ie != -1 {
				v := cfg.inFrom[ie]
				if number[v] != -1 {
					vn := number[v]
					if wDFS <= vn && vn <= lastDFS[w] {
						bpVal[bpCnt] = vn; bpNext[bpCnt] = bpHead[wDFS]; bpHead[wDFS] = bpCnt; bpCnt++
					} else {
						nbpVal[nbpCnt] = vn; nbpNext[nbpCnt] = nbpHead[wDFS]; nbpHead[wDFS] = nbpCnt; nbpCnt++
					}
				}
				ie = cfg.inNext[ie]
			}
		}

		var loopsFound int64
		markGen := 0
		for wDFS := dfsCnt - 1; wDFS >= 0; wDFS-- {
			nodePoolCnt := 0
			be := bpHead[wDFS]
			for be != -1 {
				vDFS := bpVal[be]
				if vDFS != wDFS {
					repV := ufFind(uf, vDFS)
					markGen++
					work[nodePoolCnt] = repV
					nodePoolCnt++
				} else {
					nodeType[wDFS] = 3
				}
				be = bpNext[be]
			}
			if nodePoolCnt > 0 {
				markGen++
				wlLen := 0
				for pi := 0; pi < nodePoolCnt; pi++ {
					nd := work[pi]
					if poolMark[nd] != markGen {
						poolMark[nd] = markGen
						work[wlLen] = nd
						wlLen++
					}
				}
				nodeType[wDFS] = 2
				for wi := 0; wi < wlLen; wi++ {
					x := work[wi]
					ne := nbpHead[x]
					for ne != -1 {
						y := ufFind(uf, nbpVal[ne])
						if y < wDFS || y > lastDFS[wDFS] {
							nodeType[wDFS] = 4
						} else if y != wDFS && poolMark[y] != markGen {
							poolMark[y] = markGen
							work[wlLen] = y
							wlLen++
						}
						ne = nbpNext[ne]
					}
				}
				for pi := 0; pi < wlLen; pi++ {
					nd := work[pi]
					header[nd] = wDFS
					uf[nd] = wDFS
				}
				loopsFound++
			} else if nodeType[wDFS] == 3 {
				loopsFound++
			}
		}
		totalLoops += loopsFound
		h := loopsFound
		for i := 0; i < dfsCnt; i++ {
			h = (h*131 + int64(header[i])*7 + int64(nodeType[i])) % modV
		}
		ck = (ck*31 + h) % modV
	}
	fmt.Printf("%d\n%d\n", totalLoops, ck)
}
