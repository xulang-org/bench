# Graph Analytics, CPU Emulator, AWFY Solvers & CDCL SAT Suite (Batch I)

Self-contained deterministic benchmarks covering UC Berkeley GAPBS graph kernels (pull PageRank, Dijkstra SSSP, degree-oriented Triangle Counting), a full RISC-V RV32I 32-bit CPU emulator, AWFY macro benchmarks (`DeltaBlue` incremental constraint solver & `Havlak` CFG loop finder), and a 2-watched-literal 1-UIP CDCL SAT solver. All 7 workloads provide five-language ports (`Xu`, `Go`, `C`, `Rust`, `Swift`) with LF-normalized deterministic stdout goldens.

| Benchmark | Category | Domain / Algorithm | Scale | Golden |
|---|---|---|---|---|
| `gapbs_pagerank` | `algo` | GAPBS CSR pull PageRank (`d=0.85`, dangling mass) | 8,192 nodes × 98k edges × 150 iters | `3528\n317195\n` |
| `gapbs_sssp_dijkstra` | `algo` | GAPBS binary-heap Dijkstra SSSP on weighted CSR | 8,192 nodes × 65k edges × 16 srcs | `131024\n26439295\n` |
| `gapbs_triangle_count` | `algo` | GAPBS degree-oriented CSR Triangle Counting | 4,096 nodes × 65k edges × 24 passes | `5112\n685488521\n` |
| `riscv32_emulator` | `systems` | RV32I 32-bit CPU emulator running assembled sort+hash | 64 KiB RAM × ~3.37M insns | `3373353\n1549638081\n` |
| `awfy_deltablue` | `control` | AWFY DeltaBlue incremental constraint solver | `chain(100)` + `projection(100)` × 120 | `1236240\n51623878\n` |
| `awfy_havlak` | `control` | AWFY Havlak CFG DFS + Union-Find loop finder | ~1,200 blocks × 500 rounds | `9000\n796690383\n` |
| `cdcl_sat_solver` | `algo` | 2-WL, 1-UIP clause learning & backjumping CDCL SAT | 480 3-SAT & 3-coloring CNFs | `161\n795543768\n` |
