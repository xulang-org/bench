package main

import "fmt"

type DBState struct {
	vVal, vDet, vMark, vWalk, vStay, vCHead []int64
	vCnt                                    int
	cKind, cStr, cDir, cSat, cV1, cV2       []int64
	cScale, cOff                            []int64
	cCnt                                    int
	adjC, adjNext                           []int64
	adjCnt                                  int
	markGen                                 int64
}

func newDB() *DBState {
	const maxV, maxC, maxAdj = 512, 1024, 2048
	db := &DBState{
		vVal: make([]int64, maxV), vDet: make([]int64, maxV), vMark: make([]int64, maxV),
		vWalk: make([]int64, maxV), vStay: make([]int64, maxV), vCHead: make([]int64, maxV),
		cKind: make([]int64, maxC), cStr: make([]int64, maxC), cDir: make([]int64, maxC),
		cSat: make([]int64, maxC), cV1: make([]int64, maxC), cV2: make([]int64, maxC),
		cScale: make([]int64, maxC), cOff: make([]int64, maxC),
		adjC: make([]int64, maxAdj), adjNext: make([]int64, maxAdj),
	}
	for i := 0; i < maxV; i++ {
		db.vDet[i], db.vWalk[i], db.vStay[i], db.vCHead[i] = -1, 6, 1, -1
	}
	for i := 0; i < maxC; i++ {
		db.cV1[i], db.cV2[i], db.cScale[i], db.cOff[i] = -1, -1, -1, -1
	}
	for i := 0; i < maxAdj; i++ {
		db.adjC[i], db.adjNext[i] = -1, -1
	}
	return db
}

func (db *DBState) addVar(val int64) int64 {
	id := db.vCnt
	db.vCnt++
	db.vVal[id] = val
	db.vDet[id] = -1
	db.vMark[id] = 0
	db.vWalk[id] = 6
	db.vStay[id] = 1
	db.vCHead[id] = -1
	return int64(id)
}

func (db *DBState) linkVC(v, c int64) {
	idx := db.adjCnt
	db.adjCnt++
	db.adjC[idx] = c
	db.adjNext[idx] = db.vCHead[v]
	db.vCHead[v] = int64(idx)
}

func (db *DBState) cOut(c int64) int64 {
	if db.cDir[c] == 1 { return db.cV2[c] }
	return db.cV1[c]
}
func (db *DBState) cIn(c int64) int64 {
	if db.cDir[c] == 1 { return db.cV1[c] }
	return db.cV2[c]
}

func (db *DBState) cInputsKnown(c, mark int64) bool {
	k := db.cKind[c]
	if k <= 1 { return true }
	inp := db.cIn(c)
	if db.vMark[inp] != mark && db.vStay[inp] == 0 && db.vDet[inp] != -1 { return false }
	if k == 3 {
		sc, of := db.cScale[c], db.cOff[c]
		if db.vMark[sc] != mark && db.vStay[sc] == 0 && db.vDet[sc] != -1 { return false }
		if db.vMark[of] != mark && db.vStay[of] == 0 && db.vDet[of] != -1 { return false }
	}
	return true
}

func (db *DBState) chooseMethod(c, mark int64) {
	k := db.cKind[c]
	if k <= 1 {
		v := db.cV2[c]
		if db.vMark[v] != mark && db.cStr[c] < db.vWalk[v] { db.cDir[c] = 1 } else { db.cDir[c] = 0 }
		return
	}
	v1, v2 := db.cV1[c], db.cV2[c]
	if db.vMark[v1] == mark {
		if db.vMark[v2] != mark && db.cStr[c] < db.vWalk[v2] { db.cDir[c] = 1 } else { db.cDir[c] = 0 }
		return
	}
	if db.vMark[v2] == mark {
		if db.vMark[v1] != mark && db.cStr[c] < db.vWalk[v1] { db.cDir[c] = 2 } else { db.cDir[c] = 0 }
		return
	}
	if db.vWalk[v1] < db.vWalk[v2] {
		if db.cStr[c] < db.vWalk[v1] { db.cDir[c] = 2 } else { db.cDir[c] = 0 }
	} else {
		if db.cStr[c] < db.vWalk[v2] { db.cDir[c] = 1 } else { db.cDir[c] = 0 }
	}
}

func (db *DBState) cExec(c int64) {
	k := db.cKind[c]
	if k == 2 {
		if db.cDir[c] == 1 { db.vVal[db.cV2[c]] = db.vVal[db.cV1[c]] } else { db.vVal[db.cV1[c]] = db.vVal[db.cV2[c]] }
	} else if k == 3 {
		s, o := db.vVal[db.cScale[c]], db.vVal[db.cOff[c]]
		if db.cDir[c] == 1 {
			db.vVal[db.cV2[c]] = db.vVal[db.cV1[c]]*s + o
		} else {
			d := s
			if d == 0 { d = 1 }
			db.vVal[db.cV1[c]] = (db.vVal[db.cV2[c]] - o) / d
		}
	}
}

func (db *DBState) recalc(c int64) {
	k := db.cKind[c]
	outV := db.cOut(c)
	if k <= 1 {
		db.vWalk[outV] = db.cStr[c]
		if k == 0 { db.vStay[outV] = 1 } else { db.vStay[outV] = 0 }
		if db.vStay[outV] == 1 { db.cExec(c) }
		return
	}
	inpV := db.cIn(c)
	w := db.vWalk[inpV]
	if db.cStr[c] > w { w = db.cStr[c] }
	db.vWalk[outV] = w
	st := db.vStay[inpV]
	if k == 3 && (db.vStay[db.cScale[c]] == 0 || db.vStay[db.cOff[c]] == 0) { st = 0 }
	db.vStay[outV] = st
	if st == 1 { db.cExec(c) }
}

func (db *DBState) incrementalAdd(cStart int64) {
	db.markGen++
	mark := db.markGen
	overridden := cStart
	var q [512]int64
	for overridden != -1 {
		c := overridden
		overridden = -1
		db.chooseMethod(c, mark)
		if db.cDir[c] != 0 {
			outV := db.cOut(c)
			db.vMark[outV] = mark
			overridden = db.vDet[outV]
			if overridden != -1 {
				db.cDir[overridden] = 0
				db.cSat[overridden] = 0
			}
			db.vDet[outV] = c
			db.cSat[c] = 1
			qLen := 1
			q[0] = outV
			for qi := 0; qi < qLen; qi++ {
				v := q[qi]
				ai := db.vCHead[v]
				for ai != -1 {
					dc := db.adjC[ai]
					if db.cSat[dc] == 1 && dc != db.vDet[v] {
						db.recalc(dc)
						q[qLen] = db.cOut(dc)
						qLen++
					}
					ai = db.adjNext[ai]
				}
			}
		}
	}
}

func (db *DBState) addConstraint(kind, str, v1, v2, sc, off int64) int64 {
	id := int64(db.cCnt)
	db.cCnt++
	db.cKind[id], db.cStr[id], db.cDir[id], db.cSat[id] = kind, str, 0, 0
	db.cV1[id], db.cV2[id], db.cScale[id], db.cOff[id] = v1, v2, sc, off
	if kind >= 2 { db.linkVC(v1, id) }
	db.linkVC(v2, id)
	if kind == 3 { db.linkVC(sc, id); db.linkVC(off, id) }
	db.incrementalAdd(id)
	return id
}

func (db *DBState) makePlanAndExec(sources []int64) int64 {
	db.markGen++
	mark := db.markGen
	var todo [512]int64
	tLen := 0
	for _, s := range sources { todo[tLen] = s; tLen++ }
	var executed int64
	for ti := 0; ti < tLen; ti++ {
		c := todo[ti]
		outV := db.cOut(c)
		if db.vMark[outV] != mark && db.cInputsKnown(c, mark) {
			db.cExec(c)
			executed++
			db.vMark[outV] = mark
			ai := db.vCHead[outV]
			for ai != -1 {
				dc := db.adjC[ai]
				if db.cSat[dc] == 1 && dc != db.vDet[outV] {
					todo[tLen] = dc
					tLen++
				}
				ai = db.adjNext[ai]
			}
		}
	}
	return executed
}

func main() {
	const modV int64 = 1000000007
	var totalExec, ck int64
	for rep := int64(0); rep < 120; rep++ {
		db := newDB()
		const n = 100
		vars := make([]int64, n+1)
		for i := 0; i <= n; i++ { vars[i] = db.addVar(0) }
		for i := 0; i < n; i++ { db.addConstraint(2, 0, vars[i], vars[i+1], -1, -1) }
		db.addConstraint(0, 4, -1, vars[n], -1, -1)
		editC := db.addConstraint(1, 1, -1, vars[0], -1, -1)
		srcs := []int64{editC}
		for i := int64(0); i < 100; i++ {
			db.vVal[vars[0]] = i + rep
			totalExec += db.makePlanAndExec(srcs)
			ck = (ck*31 + db.vVal[vars[n]]) % modV
		}

		db2 := newDB()
		scaleV := db2.addVar(10)
		offV := db2.addVar(1000)
		var dst, src int64 = -1, -1
		for i := int64(0); i < n; i++ {
			src = db2.addVar(i)
			dst = db2.addVar(i)
			db2.addConstraint(0, 4, -1, src, -1, -1)
			db2.addConstraint(3, 0, src, dst, scaleV, offV)
		}
		editS := db2.addConstraint(1, 1, -1, scaleV, -1, -1)
		db2.vVal[scaleV] = 5 + (rep % 7)
		totalExec += db2.makePlanAndExec([]int64{editS})
		ck = (ck*31 + db2.vVal[dst]) % modV

		editO := db2.addConstraint(1, 1, -1, offV, -1, -1)
		db2.vVal[offV] = 2000 + rep
		totalExec += db2.makePlanAndExec([]int64{editO})
		ck = (ck*31 + db2.vVal[dst]) % modV
	}
	fmt.Printf("%d\n%d\n", totalExec, ck)
}
