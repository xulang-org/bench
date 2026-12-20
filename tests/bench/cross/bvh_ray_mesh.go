package main

import (
	"fmt"
	"math"
)

const (
	modV     int64 = 1000000007
	nTris          = 1536
	maxNodes       = 4096
)

type bvhScene struct {
	v0x, v0y, v0z       [nTris]float64
	e1x, e1y, e1z       [nTris]float64
	e2x, e2y, e2z       [nTris]float64
	tminX, tminY, tminZ [nTris]float64
	tmaxX, tmaxY, tmaxZ [nTris]float64
	tcx, tcy, tcz       [nTris]float64
	order               [nTris]int32

	bminX, bminY, bminZ [maxNodes]float64
	bmaxX, bmaxY, bmaxZ [maxNodes]float64
	nLeft, nRight       [maxNodes]int32
	nStart, nCount      [maxNodes]int32
	nodeCnt             int32
}

func (s *bvhScene) buildNode(start, count int32) int32 {
	nid := s.nodeCnt
	s.nodeCnt++
	x0, y0, z0 := 1e30, 1e30, 1e30
	x1, y1, z1 := -1e30, -1e30, -1e30
	cx0, cy0, cz0 := 1e30, 1e30, 1e30
	cx1, cy1, cz1 := -1e30, -1e30, -1e30

	for i := start; i < start+count; i++ {
		t := s.order[i]
		if s.tminX[t] < x0 { x0 = s.tminX[t] }
		if s.tminY[t] < y0 { y0 = s.tminY[t] }
		if s.tminZ[t] < z0 { z0 = s.tminZ[t] }
		if s.tmaxX[t] > x1 { x1 = s.tmaxX[t] }
		if s.tmaxY[t] > y1 { y1 = s.tmaxY[t] }
		if s.tmaxZ[t] > z1 { z1 = s.tmaxZ[t] }
		if s.tcx[t] < cx0 { cx0 = s.tcx[t] }
		if s.tcy[t] < cy0 { cy0 = s.tcy[t] }
		if s.tcz[t] < cz0 { cz0 = s.tcz[t] }
		if s.tcx[t] > cx1 { cx1 = s.tcx[t] }
		if s.tcy[t] > cy1 { cy1 = s.tcy[t] }
		if s.tcz[t] > cz1 { cz1 = s.tcz[t] }
	}

	s.bminX[nid], s.bminY[nid], s.bminZ[nid] = x0, y0, z0
	s.bmaxX[nid], s.bmaxY[nid], s.bmaxZ[nid] = x1, y1, z1

	if count <= 4 {
		s.nLeft[nid], s.nRight[nid] = -1, -1
		s.nStart[nid], s.nCount[nid] = start, count
		return nid
	}

	ex, ey, ez := cx1-cx0, cy1-cy0, cz1-cz0
	axis := 0
	if ey > ex && ey >= ez {
		axis = 1
	} else if ez > ex && ez > ey {
		axis = 2
	}
	mid := 0.5 * (cx0 + cx1)
	if axis == 1 {
		mid = 0.5 * (cy0 + cy1)
	} else if axis == 2 {
		mid = 0.5 * (cz0 + cz1)
	}

	i, j := start, start+count-1
	for i <= j {
		t := s.order[i]
		cval := s.tcx[t]
		if axis == 1 {
			cval = s.tcy[t]
		} else if axis == 2 {
			cval = s.tcz[t]
		}
		if cval < mid {
			i++
		} else {
			s.order[i], s.order[j] = s.order[j], s.order[i]
			j--
		}
	}
	leftCnt := i - start
	if leftCnt == 0 || leftCnt == count {
		leftCnt = count / 2
	}
	s.nStart[nid], s.nCount[nid] = 0, 0
	s.nLeft[nid] = s.buildNode(start, leftCnt)
	s.nRight[nid] = s.buildNode(start+leftCnt, count-leftCnt)
	return nid
}

func main() {
	var s bvhScene
	var rng int64 = 98765431
	nextF := func() float64 {
		rng = (rng*1103515245 + 12345) & 2147483647
		return float64((rng>>7)&65535) / 65536.0
	}

	idx := int32(0)
	for cl := 0; cl < 24; cl++ {
		gx := float64(cl%4) - 1.5
		gy := float64((cl/4)%3) - 1.0
		gz := float64(cl/12) - 0.5
		cx := gx*4.4 + (nextF()-0.5)*1.1
		cy := gy*4.2 + (nextF()-0.5)*1.1
		cz := gz*6.5 + (nextF()-0.5)*1.4
		for k := 0; k < 64; k++ {
			ax := cx + (nextF()-0.5)*3.8
			ay := cy + (nextF()-0.5)*3.6
			az := cz + (nextF()-0.5)*3.8
			bx := ax + (nextF()-0.5)*2.2 + 0.30
			by := ay + (nextF()-0.5)*2.2 - 0.22
			bz := az + (nextF()-0.5)*2.0 + 0.18
			dx := ax + (nextF()-0.5)*2.2 - 0.18
			dy := ay + (nextF()-0.5)*2.2 + 0.34
			dz := az + (nextF()-0.5)*2.0 - 0.26
			s.v0x[idx], s.v0y[idx], s.v0z[idx] = ax, ay, az
			s.e1x[idx], s.e1y[idx], s.e1z[idx] = bx-ax, by-ay, bz-az
			s.e2x[idx], s.e2y[idx], s.e2z[idx] = dx-ax, dy-ay, dz-az
			mnx, mxx := ax, ax
			if bx < mnx { mnx = bx }; if dx < mnx { mnx = dx }
			if bx > mxx { mxx = bx }; if dx > mxx { mxx = dx }
			mny, mxy := ay, ay
			if by < mny { mny = by }; if dy < mny { mny = dy }
			if by > mxy { mxy = by }; if dy > mxy { mxy = dy }
			mnz, mxz := az, az
			if bz < mnz { mnz = bz }; if dz < mnz { mnz = dz }
			if bz > mxz { mxz = bz }; if dz > mxz { mxz = dz }
			s.tminX[idx], s.tmaxX[idx] = mnx, mxx
			s.tminY[idx], s.tmaxY[idx] = mny, mxy
			s.tminZ[idx], s.tmaxZ[idx] = mnz, mxz
			s.tcx[idx] = (ax + bx + dx) * (1.0 / 3.0)
			s.tcy[idx] = (ay + by + dy) * (1.0 / 3.0)
			s.tcz[idx] = (az + bz + dz) * (1.0 / 3.0)
			s.order[idx] = idx
			idx++
		}
	}

	root := s.buildNode(0, nTris)

	ox, oy, oz := 0.137, 0.271, -24.113
	var hits, ck int64 = 0, 0
	var stack [64]int32

	for py := 0; py < 200; py++ {
		vy := (float64(py)-99.5)*0.082 + 0.0013
		for px := 0; px < 200; px++ {
			vx := (float64(px)-99.5)*0.088 + 0.0017
			vz := 24.0
			invLen := 1.0 / math.Sqrt(vx*vx+vy*vy+vz*vz)
			dx, dy, dz := vx*invLen, vy*invLen, vz*invLen
			idxX, idxY, idxZ := 1.0/dx, 1.0/dy, 1.0/dz

			bestT := 1e30
			bestTri := int32(-1)
			sp := 1
			stack[0] = root
			for sp > 0 {
				sp--
				nd := stack[sp]
				tx1 := (s.bminX[nd] - ox) * idxX
				tx2 := (s.bmaxX[nd] - ox) * idxX
				tmin, tmax := tx1, tx2
				if tx2 < tx1 {
					tmin, tmax = tx2, tx1
				}
				ty1 := (s.bminY[nd] - oy) * idxY
				ty2 := (s.bmaxY[nd] - oy) * idxY
				if ty1 < ty2 {
					if ty1 > tmin { tmin = ty1 }
					if ty2 < tmax { tmax = ty2 }
				} else {
					if ty2 > tmin { tmin = ty2 }
					if ty1 < tmax { tmax = ty1 }
				}
				tz1 := (s.bminZ[nd] - oz) * idxZ
				tz2 := (s.bmaxZ[nd] - oz) * idxZ
				if tz1 < tz2 {
					if tz1 > tmin { tmin = tz1 }
					if tz2 < tmax { tmax = tz2 }
				} else {
					if tz2 > tmin { tmin = tz2 }
					if tz1 < tmax { tmax = tz1 }
				}
				if tmax < 0.0 || tmin > tmax || tmin >= bestT {
					continue
				}
				cnt := s.nCount[nd]
				if cnt > 0 {
					st := s.nStart[nd]
					for ii := st; ii < st+cnt; ii++ {
						ti := s.order[ii]
						pxV := dy*s.e2z[ti] - dz*s.e2y[ti]
						pyV := dz*s.e2x[ti] - dx*s.e2z[ti]
						pzV := dx*s.e2y[ti] - dy*s.e2x[ti]
						det := s.e1x[ti]*pxV + s.e1y[ti]*pyV + s.e1z[ti]*pzV
						if det > -1e-9 && det < 1e-9 {
							continue
						}
						invDet := 1.0 / det
						tvx, tvy, tvz := ox-s.v0x[ti], oy-s.v0y[ti], oz-s.v0z[ti]
						u := (tvx*pxV + tvy*pyV + tvz*pzV) * invDet
						if u < 0.0 || u > 1.0 {
							continue
						}
						qx := tvy*s.e1z[ti] - tvz*s.e1y[ti]
						qy := tvz*s.e1x[ti] - tvx*s.e1z[ti]
						qz := tvx*s.e1y[ti] - tvy*s.e1x[ti]
						v := (dx*qx + dy*qy + dz*qz) * invDet
						if v < 0.0 || u+v > 1.0 {
							continue
						}
						t := (s.e2x[ti]*qx + s.e2y[ti]*qy + s.e2z[ti]*qz) * invDet
						if t > 1e-5 && t < bestT {
							bestT = t
							bestTri = ti
						}
					}
				} else {
					stack[sp] = s.nRight[nd]
					sp++
					stack[sp] = s.nLeft[nd]
					sp++
				}
			}
			if bestTri >= 0 {
				hits++
				tq := int64(math.Floor(bestT * 100.0))
				ck = (ck*31 + int64(bestTri)*13 + tq) % modV
			}
		}
	}

	fmt.Printf("%d\n%d\n", hits, ck)
}
