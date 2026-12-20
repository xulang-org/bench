package main

import "fmt"

const (
	modV     int64 = 1000000007
	nVerts         = 512
	src            = 0
	sink           = 511
	layers         = 15
	per            = 34
	infCap   int64 = 1000000000000
	maxEdges       = 6600
)

type dinic struct {
	head  [nVerts]int32
	to    [maxEdges]int32
	cap   [maxEdges]int64
	nxt   [maxEdges]int32
	level [nVerts]int32
	q     [nVerts]int32
	cur   [nVerts]int32
	ecnt  int32
}

func (d *dinic) addEdge(u, v int32, c int64) {
	e := d.ecnt
	d.to[e] = v
	d.cap[e] = c
	d.nxt[e] = d.head[u]
	d.head[u] = e
	e2 := e + 1
	d.to[e2] = u
	d.cap[e2] = 0
	d.nxt[e2] = d.head[v]
	d.head[v] = e2
	d.ecnt = e + 2
}

func (d *dinic) dfs(u int32, pushed int64) int64 {
	if u == sink || pushed == 0 {
		return pushed
	}
	e := d.cur[u]
	for e != -1 {
		d.cur[u] = e
		if d.cap[e] > 0 {
			v := d.to[e]
			if d.level[v] == d.level[u]+1 {
				mn := pushed
				if d.cap[e] < mn {
					mn = d.cap[e]
				}
				tr := d.dfs(v, mn)
				if tr > 0 {
					d.cap[e] -= tr
					d.cap[e^1] += tr
					return tr
				}
			}
		}
		e = d.nxt[e]
	}
	return 0
}

func main() {
	var d dinic
	var totalFlow, ck int64 = 0, 0

	for g := int64(0); g < 64; g++ {
		rng := (1234567 + g*1000003) & 2147483647
		d.ecnt = 0
		for i := 0; i < nVerts; i++ {
			d.head[i] = -1
		}

		for j := int32(0); j < per; j++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			d.addEdge(src, 1+j, 80+((rng>>8)%320))
		}

		for L := int32(0); L < layers; L++ {
			base := 1 + L*per
			for j := int32(0); j < per; j++ {
				u := base + j
				if L+1 < layers {
					nbase := 1 + (L+1)*per
					for k := int32(0); k < 5; k++ {
						rng = (rng*1103515245 + 12345) & 2147483647
						dst := (j + k*7 + int32((rng>>16)%5)) % per
						d.addEdge(u, nbase+dst, 12+((rng>>8)%110))
					}
				}
				if L+2 < layers && (j&1) == 0 {
					sbase := 1 + (L+2)*per
					rng = (rng*1103515245 + 12345) & 2147483647
					dst := (j + 11 + int32((rng>>16)%7)) % per
					d.addEdge(u, sbase+dst, 15+((rng>>8)%60))
				}
				rng = (rng*1103515245 + 12345) & 2147483647
				d.addEdge(u, base+((j+1)%per), 5+((rng>>8)%45))
			}
		}

		lbase := int32(1 + (layers-1)*per)
		for j := int32(0); j < per; j++ {
			rng = (rng*1103515245 + 12345) & 2147483647
			d.addEdge(lbase+j, sink, 80+((rng>>8)%320))
		}

		var flow, phases int64 = 0, 0
		for {
			for i := 0; i < nVerts; i++ {
				d.level[i] = -1
			}
			d.level[src] = 0
			qh, qt := 0, 1
			d.q[0] = src
			for qh < qt {
				u := d.q[qh]
				qh++
				for e := d.head[u]; e != -1; e = d.nxt[e] {
					if d.cap[e] > 0 {
						v := d.to[e]
						if d.level[v] < 0 {
							d.level[v] = d.level[u] + 1
							d.q[qt] = v
							qt++
						}
					}
				}
			}
			if d.level[sink] < 0 {
				break
			}
			phases++
			for i := 0; i < nVerts; i++ {
				d.cur[i] = d.head[i]
			}
			for {
				p := d.dfs(src, infCap)
				if p == 0 {
					break
				}
				flow += p
			}
		}
		totalFlow += flow
		ck = (ck*31 + flow*17 + phases*7) % modV
	}

	fmt.Printf("%d\n%d\n", totalFlow, ck)
}
