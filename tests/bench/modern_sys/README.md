# Batch L：现代系统、数值计算、密码学、VM 与 3D BVH 套件（6 语言原生对照，含 Zig）

本批次新增 8 项零重叠跨语言负载（总注册跨语言负载 `153 -> 161`），并首次引入**原生 Zig（`zig build-exe -OReleaseSafe` 与 `-OReleaseFast`，Zig 0.17.1+）**作为第六门原生对照语言（与 Xu、Go、C/Clang、Rust、Swift 同台评测）。

除本批次 8 题默认包含原生 `.zig` 端口外，另有 10 项核心基础/经典代表负载（`startup`、`loop_sum`、`fib`、`matmul`、`sieve_primes`、`sort_lcg`、`map_ops`、`plb2_nqueen`、`scimark_fft`、`awfy_richards`）同步补充了原生 `.zig` 端口，`scripts/bench_crosslang.py` 会自动发现并评测所有具备 `tests/bench/cross/<name>.zig` 的负载。

## 负载清单

| 负载 | 类别 | 核心算法与规模 | 对照语言 |
|---|---|---|---|
| `polybench_cholesky` | `algo` | PolyBench 风格 160 阶对称正定矩阵原地 Cholesky $LL^T$ 分解 + 前后代三角求解（30 轮） | Xu / Go / C / Rust / Swift / Zig |
| `polybench_fdtd_2d` | `graphics` | PolyBench 风格 $128 \times 128$ 二维 Maxwell 电磁波耦合 FDTD 差分模板（180 步） | Xu / Go / C / Rust / Swift / Zig |
| `blake3_merkle` | `crypto` | BLAKE3 v1.0 官方压缩函数（1 KiB 分块 + 7 轮置换 + 二叉 Merkle CV 栈归并，60 轮 × 32 KiB） | Xu / Go / C / Rust / Swift / Zig |
| `rans_entropy_codec` | `systems` | 32 位查表式 rANS 非对称数字系统熵编码（逆向）与无损解码（正向，64 符号 × 64K × 20 轮） | Xu / Go / C / Rust / Swift / Zig |
| `wasm_stack_vm` | `control` | WebAssembly MVP 风格结构化栈字节码虚拟机（24 条操作码、调用帧/局部变量/线性内存，约 548 万步） | Xu / Go / C / Rust / Swift / Zig |
| `roaring_bitmap_ops` | `storage` | Roaring 混合容器压缩位图（Array $\le 64$ vs 4096-bit Bitmap，`AND`/`OR`/`XOR`/`ANDNOT` + `rank(x)`，600 复合查询） | Xu / Go / C / Rust / Swift / Zig |
| `dinic_maxflow` | `algo` | Dinic 阻塞流最大流求解器（BFS 层次图 + DFS 当前弧优化，64 张 512 点分层带侧向/跨层残余图） | Xu / Go / C / Rust / Swift / Zig |
| `bvh_ray_mesh` | `graphics` | 3D 二叉 BVH 包围盒树构建（1536 个空间簇三角形）与 Möller-Trumbore 光线求交（$200 \times 200 = 40{,}000$ 射线） | Xu / Go / C / Rust / Swift / Zig |

## Zig 评测口径

- 使用**纯原生 `.zig` 实现**并通过 `zig build-exe` 编译，绝不使用 `zig cc` 复用 `.c` 文件；
- 同时采集 `zig -OReleaseSafe`（保留溢出/越界安全检查，对应安全系统语言默认语义）与 `zig -OReleaseFast`（关闭运行时安全检查的最高速优化），并各自独立配置临时 `--cache-dir` / `--global-cache-dir`；
- 与其余语言共用相同的确定性输入、相同的 stdout 金标检验、相同的 RSS 采样协议和 `.text` 代码段大小统计；
- 在汇总报告中，`-OReleaseFast` 作为默认最佳耗时/体积参考（缺省时回退 `-OReleaseSafe`），同时保留全部档位原始结果。
