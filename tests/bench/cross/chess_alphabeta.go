package main

import "fmt"

type ChessState struct {
	board   [64]int
	zob     [13 * 64]int64
	ttKey   [16384]int64
	ttVal   [16384]int
	ttDepth [16384]int
	ttFlag  [16384]int
	ttMove  [16384]int
	mvBuf   [16 * 128]int
	pval    [7]int
	nodes   int64
	hash    int64
}

func newChess() *ChessState {
	cs := &ChessState{pval: [7]int{0, 100, 320, 330, 500, 900, 20000}}
	var rng int64 = 88776655
	for i := 0; i < 13*64; i++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		hi := rng
		rng = (rng*1103515245 + 12345) & 2147483647
		lo := rng
		cs.zob[i] = ((hi & 1073741823) << 31) | lo
	}
	for i := 0; i < 16384; i++ {
		cs.ttDepth[i] = -1
	}
	return cs
}

func evalBoard(cs *ChessState, stm int) int {
	sc := 0
	for sq := 0; sq < 64; sq++ {
		p := cs.board[sq]
		if p != 0 {
			r, f := sq>>3, sq&7
			cr := r
			if cr > 3 { cr = 7 - cr }
			cf := f
			if cf > 3 { cf = 7 - cf }
			center := (cr + cf) * 4
			if p > 0 {
				sc += cs.pval[p] + center
				if p == 1 { sc += (7 - r) * 5 }
			} else {
				ap := -p
				sc -= cs.pval[ap] + center
				if ap == 1 { sc -= r * 5 }
			}
		}
	}
	return sc * stm
}

var kDr = [8]int{-2, -2, -1, -1, 1, 1, 2, 2}
var kDf = [8]int{-1, 1, -2, 2, -2, 2, -1, 1}
var sDr = [8]int{-1, 1, 0, 0, -1, -1, 1, 1}
var sDf = [8]int{0, 0, -1, 1, -1, 1, -1, 1}

func genMoves(cs *ChessState, ply, stm, capsOnly, ttMv int) int {
	base := ply * 128
	cnt := 0
	for sq := 0; sq < 64; sq++ {
		p := cs.board[sq]
		if (stm == 1 && p > 0) || (stm == -1 && p < 0) {
			ap := p * stm
			r, f := sq>>3, sq&7
			if ap == 1 {
				dr := -1
				if stm == -1 { dr = 1 }
				nr := r + dr
				if nr >= 0 && nr < 8 {
					if capsOnly == 0 {
						tsq := nr*8 + f
						if cs.board[tsq] == 0 {
							sc := 10
							if nr == 0 || nr == 7 { sc = 800 }
							mv := (sq << 6) | tsq
							if mv == ttMv { sc += 10000 }
							cs.mvBuf[base+cnt] = (sc << 16) | mv
							cnt++
							if (stm == 1 && r == 6) || (stm == -1 && r == 1) {
								tsq2 := (r+dr*2)*8 + f
								if cs.board[tsq2] == 0 {
									mv2 := (sq << 6) | tsq2
									sc2 := 15
									if mv2 == ttMv { sc2 += 10000 }
									cs.mvBuf[base+cnt] = (sc2 << 16) | mv2
									cnt++
								}
							}
						}
					}
					for df := -1; df <= 1; df += 2 {
						nf := f + df
						if nf >= 0 && nf < 8 {
							tsq := nr*8 + nf
							tp := cs.board[tsq]
							if tp*stm < 0 {
								sc := 1000 + cs.pval[-tp*stm] - 10
								mv := (sq << 6) | tsq
								if mv == ttMv { sc += 10000 }
								cs.mvBuf[base+cnt] = (sc << 16) | mv
								cnt++
							}
						}
					}
				}
			} else if ap == 2 {
				for k := 0; k < 8; k++ {
					nr, nf := r+kDr[k], f+kDf[k]
					if nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
						tsq := nr*8 + nf
						tp := cs.board[tsq]
						if tp == 0 && capsOnly == 0 {
							mv := (sq << 6) | tsq
							sc := 25
							if mv == ttMv { sc += 10000 }
							cs.mvBuf[base+cnt] = (sc << 16) | mv
							cnt++
						} else if tp*stm < 0 {
							mv := (sq << 6) | tsq
							sc := 1000 + cs.pval[-tp*stm] - 32
							if mv == ttMv { sc += 10000 }
							cs.mvBuf[base+cnt] = (sc << 16) | mv
							cnt++
						}
					}
				}
			} else if ap == 6 {
				for dr := -1; dr <= 1; dr++ {
					for df := -1; df <= 1; df++ {
						if dr != 0 || df != 0 {
							nr, nf := r+dr, f+df
							if nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
								tsq := nr*8 + nf
								tp := cs.board[tsq]
								if tp == 0 && capsOnly == 0 {
									mv := (sq << 6) | tsq
									sc := 5
									if mv == ttMv { sc += 10000 }
									cs.mvBuf[base+cnt] = (sc << 16) | mv
									cnt++
								} else if tp*stm < 0 {
									mv := (sq << 6) | tsq
									sc := 1000 + cs.pval[-tp*stm] - 200
									if mv == ttMv { sc += 10000 }
									cs.mvBuf[base+cnt] = (sc << 16) | mv
									cnt++
								}
							}
						}
					}
				}
			} else {
				dBeg, dEnd := 0, 8
				if ap == 3 { dBeg, dEnd = 4, 8 } else if ap == 4 { dBeg, dEnd = 0, 4 }
				for d := dBeg; d < dEnd; d++ {
					dr, df := sDr[d], sDf[d]
					nr, nf := r+dr, f+df
					for nr >= 0 && nr < 8 && nf >= 0 && nf < 8 {
						tsq := nr*8 + nf
						tp := cs.board[tsq]
						if tp == 0 {
							if capsOnly == 0 {
								mv := (sq << 6) | tsq
								sc := 20
								if mv == ttMv { sc += 10000 }
								cs.mvBuf[base+cnt] = (sc << 16) | mv
								cnt++
							}
							nr += dr; nf += df
						} else {
							if tp*stm < 0 {
								mv := (sq << 6) | tsq
								sc := 1000 + cs.pval[-tp*stm] - ap*10
								if mv == ttMv { sc += 10000 }
								cs.mvBuf[base+cnt] = (sc << 16) | mv
								cnt++
							}
							break
						}
					}
				}
			}
		}
	}
	return cnt
}

func qsearch(cs *ChessState, ply, alpha, beta, stm int) int {
	cs.nodes++
	standPat := evalBoard(cs, stm)
	if standPat >= beta { return beta }
	if standPat > alpha { alpha = standPat }
	if ply >= 12 { return alpha }
	cnt := genMoves(cs, ply, stm, 1, 0)
	base := ply * 128
	for i := 0; i < cnt; i++ {
		bestJ, bestS := i, cs.mvBuf[base+i]
		for j := i + 1; j < cnt; j++ {
			if cs.mvBuf[base+j] > bestS { bestS = cs.mvBuf[base+j]; bestJ = j }
		}
		cs.mvBuf[base+bestJ], cs.mvBuf[base+i] = cs.mvBuf[base+i], bestS
		mv := bestS & 4095
		fromSq, toSq := mv>>6, mv&63
		mover, cap := cs.board[fromSq], cs.board[toSq]
		if cap == 6 || cap == -6 { return 19000 - ply }
		oldH := cs.hash
		newP := mover
		if (mover == 1 && (toSq>>3) == 0) || (mover == -1 && (toSq>>3) == 7) { newP = 5 * stm }
		cs.board[fromSq] = 0; cs.board[toSq] = newP
		cs.hash = oldH ^ cs.zob[(mover+6)*64+fromSq] ^ cs.zob[(cap+6)*64+toSq] ^ cs.zob[(newP+6)*64+toSq]
		score := -qsearch(cs, ply+1, -beta, -alpha, -stm)
		cs.board[fromSq] = mover; cs.board[toSq] = cap; cs.hash = oldH
		if score >= beta { return beta }
		if score > alpha { alpha = score }
	}
	return alpha
}

func alphabeta(cs *ChessState, ply, depth, alpha, beta, stm int) int {
	if depth <= 0 { return qsearch(cs, ply, alpha, beta, stm) }
	cs.nodes++
	origAlpha := alpha
	key := cs.hash ^ int64(stm+2)
	idx := key & 16383
	ttMv := 0
	if cs.ttFlag[idx] != 0 && cs.ttKey[idx] == key {
		ttMv = cs.ttMove[idx]
		if cs.ttDepth[idx] >= depth {
			tv, tf := cs.ttVal[idx], cs.ttFlag[idx]
			if tf == 1 { return tv }
			if tf == 2 && tv > alpha { alpha = tv }
			if tf == 3 && tv < beta { beta = tv }
			if alpha >= beta { return tv }
		}
	}
	cnt := genMoves(cs, ply, stm, 0, ttMv)
	if cnt == 0 { return 0 }
	base := ply * 128
	bestVal, bestMv := -50000, 0
	for i := 0; i < cnt; i++ {
		bestJ, bestS := i, cs.mvBuf[base+i]
		for j := i + 1; j < cnt; j++ {
			if cs.mvBuf[base+j] > bestS { bestS = cs.mvBuf[base+j]; bestJ = j }
		}
		cs.mvBuf[base+bestJ], cs.mvBuf[base+i] = cs.mvBuf[base+i], bestS
		mv := bestS & 4095
		fromSq, toSq := mv>>6, mv&63
		mover, cap := cs.board[fromSq], cs.board[toSq]
		if cap == 6 || cap == -6 { return 19000 - ply }
		oldH := cs.hash
		newP := mover
		if (mover == 1 && (toSq>>3) == 0) || (mover == -1 && (toSq>>3) == 7) { newP = 5 * stm }
		cs.board[fromSq] = 0; cs.board[toSq] = newP
		cs.hash = oldH ^ cs.zob[(mover+6)*64+fromSq] ^ cs.zob[(cap+6)*64+toSq] ^ cs.zob[(newP+6)*64+toSq]
		score := -alphabeta(cs, ply+1, depth-1, -beta, -alpha, -stm)
		cs.board[fromSq] = mover; cs.board[toSq] = cap; cs.hash = oldH
		if score > bestVal { bestVal, bestMv = score, mv }
		if score > alpha { alpha = score }
		if alpha >= beta { break }
	}
	flag := 1
	if bestVal <= origAlpha { flag = 3 } else if bestVal >= beta { flag = 2 }
	cs.ttKey[idx] = key; cs.ttVal[idx] = bestVal; cs.ttDepth[idx] = depth; cs.ttFlag[idx] = flag; cs.ttMove[idx] = bestMv
	return bestVal
}

func setupPosition(cs *ChessState, posID int) {
	for i := 0; i < 64; i++ { cs.board[i] = 0 }
	cs.board[60], cs.board[4] = 6, -6
	rng := int64(1000003 + posID*97777)
	wPcs := [5]int{4, 4, 5, 3, 2}
	for k := 0; k < 5; k++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		wsq := 32 + int(rng%32)
		for cs.board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 32) }
		cs.board[wsq] = wPcs[k]
		rng = (rng*1103515245 + 12345) & 2147483647
		bsq := int(rng % 32)
		for cs.board[bsq] != 0 { bsq = (bsq + 1) % 32 }
		cs.board[bsq] = -wPcs[k]
	}
	for k := 0; k < 5; k++ {
		rng = (rng*1103515245 + 12345) & 2147483647
		wsq := 32 + int(rng%24)
		for cs.board[wsq] != 0 { wsq = 32 + ((wsq + 1) % 24) }
		cs.board[wsq] = 1
		rng = (rng*1103515245 + 12345) & 2147483647
		bsq := 8 + int(rng%24)
		for cs.board[bsq] != 0 { bsq = 8 + ((bsq + 1) % 24) }
		cs.board[bsq] = -1
	}
	var h int64
	for i := 0; i < 64; i++ { h ^= cs.zob[(cs.board[i]+6)*64+i] }
	cs.hash = h
}

func main() {
	const modV int64 = 1000000007
	cs := newChess()
	var ck int64
	for pos := 0; pos < 6; pos++ {
		for i := 0; i < 16384; i++ { cs.ttFlag[i] = 0 }
		setupPosition(cs, pos)
		score := alphabeta(cs, 0, 4, -40000, 40000, 1)
		bestMv := cs.ttMove[(cs.hash^3)&16383]
		ck = (ck*31 + int64(score+50000)*17 + int64(bestMv)) % modV
	}
	fmt.Println(cs.nodes)
	fmt.Println(ck)
}
