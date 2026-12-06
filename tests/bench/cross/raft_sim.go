package main

import "fmt"

func main() {
	const modV int64 = 1000000007
	const nNodes = 5
	const maxLog = 32768
	const nTicks = 24000
	const qCap = 128

	var role [nNodes]int
	var term [nNodes]int
	var votedFor [nNodes]int
	var votesGot [nNodes]int
	var elecTimer [nNodes]int
	var commitIdx [nNodes]int
	var lastApplied [nNodes]int
	var logLen [nNodes]int
	var isolated [nNodes]int

	for i := 0; i < nNodes; i++ {
		votedFor[i] = -1
		elecTimer[i] = 5 + i*3
		logLen[i] = 1
	}

	logTerm := make([]int, nNodes*maxLog)
	logCmd := make([]int64, nNodes*maxLog)
	nextIdx := make([]int, nNodes*nNodes)
	matchIdx := make([]int, nNodes*nNodes)
	for i := range nextIdx {
		nextIdx[i] = 1
	}
	kv := make([]int64, nNodes*64)

	var mType, mSrc, mDst, mTerm, mA, mB, mC, mE, mDeliver [qCap]int
	var mD [qCap]int64
	for i := 0; i < qCap; i++ {
		mDeliver[i] = -1
	}

	enqueue := func(mt, src, dst, mterm, ma, mb, mc int, md int64, me, deliver int) {
		for s := 0; s < qCap; s++ {
			if mDeliver[s] == -1 {
				mType[s], mSrc[s], mDst[s], mTerm[s] = mt, src, dst, mterm
				mA[s], mB[s], mC[s], mD[s], mE[s], mDeliver[s] = ma, mb, mc, md, me, deliver
				return
			}
		}
	}

	var rng int64 = 718293045
	var totalCommitted, ck int64
	curLeader := -1

	for tick := 0; tick < nTicks; tick++ {
		for ni := 0; ni < nNodes; ni++ {
			isolated[ni] = 0
		}
		if (tick%500) >= 220 && (tick%500) < 280 {
			epoch := tick / 500
			bad1 := (epoch * 2) % nNodes
			isolated[bad1] = 1
			if (epoch & 1) == 0 {
				isolated[(bad1+1)%nNodes] = 1
			}
		}

		if curLeader != -1 && role[curLeader] == 2 && isolated[curLeader] == 0 {
			if logLen[curLeader]-commitIdx[curLeader] < 16 && logLen[curLeader] < maxLog-2 {
				rng = (rng*1103515245 + 12345) & 2147483647
				op := rng % 3
				key := (rng >> 8) & 63
				val := 1 + ((rng >> 14) % 997)
				cmd := op*640000 + key*10000 + val
				idx := logLen[curLeader]
				off := curLeader*maxLog + idx
				logTerm[off] = term[curLeader]
				logCmd[off] = cmd
				logLen[curLeader] = idx + 1
				matchIdx[curLeader*nNodes+curLeader] = idx
			}
		}

		for qi := 0; qi < qCap; qi++ {
			if mDeliver[qi] != -1 && mDeliver[qi] <= tick {
				mt, src, dst, mterm := mType[qi], mSrc[qi], mDst[qi], mTerm[qi]
				ma, mb, mc, md, me := mA[qi], mB[qi], mC[qi], mD[qi], mE[qi]
				mDeliver[qi] = -1
				if isolated[src] == 0 && isolated[dst] == 0 {
					if mterm > term[dst] {
						term[dst] = mterm
						role[dst] = 0
						votedFor[dst] = -1
						if dst == curLeader {
							curLeader = -1
						}
					}
					if mt == 0 {
						myLastIdx := logLen[dst] - 1
						myLastTerm := logTerm[dst*maxLog+myLastIdx]
						upToDate := (mb > myLastTerm) || (mb == myLastTerm && ma >= myLastIdx)
						granted := 0
						if mterm >= term[dst] && (votedFor[dst] == -1 || votedFor[dst] == src) && upToDate {
							votedFor[dst] = src
							elecTimer[dst] = 18 + ((dst*3 + (tick & 7)) % 7)
							granted = 1
						}
						enqueue(1, dst, src, term[dst], granted, 0, 0, 0, 0, tick+1)
					} else if mt == 1 {
						if role[dst] == 1 && mterm == term[dst] && ma == 1 {
							votesGot[dst]++
							if votesGot[dst] >= 3 {
								role[dst] = 2
								curLeader = dst
								for p := 0; p < nNodes; p++ {
									nextIdx[dst*nNodes+p] = logLen[dst]
									if p == dst {
										matchIdx[dst*nNodes+p] = logLen[dst] - 1
									} else {
										matchIdx[dst*nNodes+p] = 0
									}
								}
							}
						}
					} else if mt == 2 {
						ok := 0
						ackIdx := logLen[dst] - 1
						if mterm >= term[dst] {
							role[dst] = 0
							elecTimer[dst] = 12 + ((dst*5 + (tick & 7)) % 8)
							if ma < logLen[dst] && logTerm[dst*maxLog+ma] == mb {
								ok = 1
								if mc > 0 {
									niIdx := ma + 1
									if niIdx < maxLog {
										logTerm[dst*maxLog+niIdx] = mc
										logCmd[dst*maxLog+niIdx] = md
										logLen[dst] = niIdx + 1
									}
									ackIdx = ma + 1
								} else {
									ackIdx = ma
								}
								newC := me
								if logLen[dst]-1 < newC {
									newC = logLen[dst] - 1
								}
								if newC > commitIdx[dst] {
									commitIdx[dst] = newC
								}
							} else if ma < logLen[dst] {
								ackIdx = ma
							}
						}
						enqueue(3, dst, src, term[dst], ok, ackIdx, 0, 0, 0, tick+1)
					} else {
						if role[dst] == 2 && mterm == term[dst] {
							idxP := dst*nNodes + src
							if ma == 1 {
								if mb > matchIdx[idxP] {
									matchIdx[idxP] = mb
								}
								if mb+1 > nextIdx[idxP] {
									nextIdx[idxP] = mb + 1
								}
								for nn := logLen[dst] - 1; nn > commitIdx[dst]; nn-- {
									if logTerm[dst*maxLog+nn] == term[dst] {
										cnt := 0
										for p := 0; p < nNodes; p++ {
											if matchIdx[dst*nNodes+p] >= nn {
												cnt++
											}
										}
										if cnt >= 3 {
											commitIdx[dst] = nn
											break
										}
									}
								}
							} else {
								if mb > 0 && mb < nextIdx[idxP] {
									nextIdx[idxP] = mb
								} else if nextIdx[idxP] > 1 {
									nextIdx[idxP]--
								}
							}
						}
					}
				}
			}
		}

		for nd := 0; nd < nNodes; nd++ {
			if role[nd] == 2 {
				for p := 0; p < nNodes; p++ {
					if p != nd {
						nx := nextIdx[nd*nNodes+p]
						prevI := nx - 1
						prevT := logTerm[nd*maxLog+prevI]
						et := 0
						var ec int64
						if nx < logLen[nd] {
							et = logTerm[nd*maxLog+nx]
							ec = logCmd[nd*maxLog+nx]
						}
						enqueue(2, nd, p, term[nd], prevI, prevT, et, ec, commitIdx[nd], tick+1)
					}
				}
			} else {
				elecTimer[nd]--
				if elecTimer[nd] <= 0 {
					term[nd]++
					role[nd] = 1
					votedFor[nd] = nd
					votesGot[nd] = 1
					elecTimer[nd] = 25 + ((nd*5 + (tick & 7)) % 9)
					li := logLen[nd] - 1
					lt := logTerm[nd*maxLog+li]
					for p := 0; p < nNodes; p++ {
						if p != nd {
							enqueue(0, nd, p, term[nd], li, lt, 0, 0, 0, tick+1)
						}
					}
				}
			}
			for lastApplied[nd] < commitIdx[nd] {
				lastApplied[nd]++
				ai := lastApplied[nd]
				cmd := logCmd[nd*maxLog+ai]
				op := cmd / 640000
				rem := cmd % 640000
				key := rem / 10000
				val := rem % 10000
				kidx := nd*64 + int(key)
				if op == 0 {
					kv[kidx] = val
				} else if op == 1 {
					kv[kidx] = (kv[kidx] + val) % 1000000
				} else {
					kv[kidx] ^= val
				}
				totalCommitted++
				ck = (ck*31 + int64(nd*7+ai) + kv[kidx]) % modV
			}
		}
	}
	fmt.Println(totalCommitted)
	fmt.Println(ck)
}
