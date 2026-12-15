# Batch L：现代系统、数值计算、密码学、VM 与 3D BVH 套件

本批次新增 8 项零重叠跨语言负载（总注册跨语言负载 `153 -> 161`），提供 Xu、Go、C（Clang）、Rust 四语言原生对照评测。

## 负载清单

| 负载 | 类别 | 核心算法与规模 | 对照语言 |
|---|---|---|---|
| `polybench_cholesky` | `algo` | PolyBench 风格 160 阶对称正定矩阵原地 Cholesky $LL^T$ 分解 + 前后代三角求解（30 轮） | Xu / Go / C / Rust |
| `polybench_fdtd_2d` | `graphics` | PolyBench 风格 $128 \times 128$ 二维 Maxwell 电磁波耦合 FDTD 差分模板（180 步） | Xu / Go / C / Rust |
| `blake3_merkle` | `crypto` | BLAKE3 v1.0 官方压缩函数（1 KiB 分块 + 7 轮置换 + 二叉 Merkle CV 栈归并，60 轮 × 32 KiB） | Xu / Go / C / Rust |
| `rans_entropy_codec` | `systems` | 32 位查表式 rANS 非对称数字系统熵编码（逆向）与无损解码（正向，64 符号 × 64K × 20 轮） | Xu / Go / C / Rust |
| `wasm_stack_vm` | `control` | WebAssembly MVP 风格结构化栈字节码虚拟机（24 条操作码、调用帧/局部变量/线性内存，约 548 万步） | Xu / Go / C / Rust |
| `roaring_bitmap_ops` | `storage` | Roaring 混合容器压缩位图（Array $\le 64$ vs 4096-bit Bitmap，`AND`/`OR`/`XOR`/`ANDNOT` + `rank(x)`，600 复合查询） | Xu / Go / C / Rust |
| `dinic_maxflow` | `algo` | Dinic 阻塞流最大流求解器（BFS 层次图 + DFS 当前弧优化，64 张 512 点分层带侧向/跨层残余图） | Xu / Go / C / Rust |
| `bvh_ray_mesh` | `graphics` | 3D 二叉 BVH 包围盒树构建（1536 个空间簇三角形）与 Möller-Trumbore 光线求交（$200 \times 200 = 40{,}000$ 射线） | Xu / Go / C / Rust |
