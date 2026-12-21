# Xu 基准与横测

[English](README.en.md) · [简体中文](README.md)

Xu 基准工具与负载的独立仓库，覆盖选定的语言能力、标准库、优化模式、编译时间、
Benchmarks Game、Clang 差距、资源曲线与 stdout 金标。

默认与 `xu` 放在同级目录；可通过 `XU_ROOT=/path/to/xu` 选择编译器源码仓库。
编译器与标准库仍由 Xu 仓库构建，本仓库维护负载、对照实现和测量方法。
Xu 负载通过 Xu 的 hosted seed resolver 选择产品编译器，并通过 hermetic
wrapper 编译。跨语言对照需要相应语言的工具链。运行时对拍比较同一
编译器的默认优化与 `--no-opt`。这些负载的结果对应各自的输入与环境。

从本仓库根目录执行以下命令。需要 Make、Python 3、Bash；`make test` 另需
`pytest`（可在虚拟环境中用 `python3 -m pip install pytest` 安装）。
实际编译 Xu 负载前，须在 `XU_ROOT` 中准备可执行的 hosted 产品编译器
（通常为 `bin/xu`；参见 [Xu 仓库说明](https://github.com/xulang-org/xu)）；列出负载和运行
Python 测试不需要先构建 Xu。跨语言测试按已安装的 Clang、Clang++、Rust、Go 等工具链运行可用对照，报告中的缺失项不能视为测量结果。

```sh
export XU_ROOT="${XU_ROOT:-$(cd ../xu && pwd)}"
make list
make crosslang ARGS="--quick --benches=loop_sum --iters=1 --sample-ms=0"
make game ARGS="--verify-only --benches=nbody"
bash scripts/bench_stdlib.sh --benches=rand_read --iters=1
make opt-levels ARGS="--quick --check"
python3 scripts/bench_clang_gap_manifest.py
make test
```

Windows 原生 Python 的性能入口会通过 Git for Windows Bash 调用相同的隔离编译包装器，
保留参数边界和编译器退出状态。请安装 Git for Windows，并确保 Bash 中的 `python3`
指向可用的 Python 3 解释器。可从 PowerShell 直接运行：

```powershell
$env:XU_ROOT = (Resolve-Path ../xu).Path
python scripts/bench_opt_levels.py --xu ../xu/bin/xu.exe --quick --check
python scripts/bench_stdlib.py --xu ../xu/bin/xu.exe --iters=7 --discard-first
python -m pytest tests scripts/test_bench_game.py
```

Windows 的 Xu 编译 wall time 包含隔离包装器开销。评测驱动现通过 Win32 Job Object 绑定编译子进程树（`JobObjectBasicAccountingInformation` 与 `PeakJobMemoryUsed`），直接读取编译器子进程树汇总的 CPU 时间与峰值内存；仅在宿主环境不支持绑定 Job Object 时，编译 CPU/RSS 才回退显示为 `nan`（不可用）。
已生成的 Xu 程序仍直接执行，运行 CPU/RSS 按目标进程采集。
RSS 表头标明实际采样协议。编译器提供 `--timings` 时，报告显示各编译阶段的耗时。
优化模式采样在测得默认模式的基线前使用 60 秒超时，随后按该基线计算超时。
首轮预热死锁会记录为失败样本，并继续检查其他配置。
标准库文件 I/O 负载在临时目录创建或文件写入失败时返回非零状态，避免将错误标记
误存为成功的性能样本。

更多负载说明见 [套件索引](tests/bench/README.md)。当前已注册 161 项跨语言负载（可通过 `make list` 查看完整清单），除既有基础能力、标准库/密码学及 [Osprey 24 题](tests/bench/osprey/README.md) 外，还覆盖以下扩充专题：
- 标准库正则热路径 2 题：`regexp_log_ops`、`regexp_search_cap`（Go 标准库 `regexp`、C/C++ `libpcre2-8`、Rust `regex` crate 全平台对照）；
- 经典数据结构、流密码与编解码 5 题：`avl_tree`、`chacha20_stream`、`huffman_coding`、`json_tokenizer`、`lzw_codec`（各提供 5 语言端口）；
- [PLB2 3 题](tests/bench/plb2/README.md)：`plb2_nqueen`、`plb2_sudoku`、`plb2_bedcov`（MIT 来源，5 语言端口）；
- 并发调度 2 题：`thread_ring`（Go / C / C++ / Rust）、`skynet`（Go / C++ / Rust）；
- [SciMark2 5 题](tests/bench/scimark2/README.md)：`scimark_montecarlo`、`scimark_sor`、`scimark_lu`、`scimark_sparse`、`scimark_fft`（NIST 数值计算核，5 语言端口；Unix C/C++ 自动附加 `-lm`）；
- [AWFY 与进阶 8 题](tests/bench/awfy/README.md)：`awfy_richards`、`awfy_json_parser`、`brainfuck_vm`、`regex_nfa`、`treap_ops`、`astar_maze`、`levenshtein_dp`、`csv_aggregate`（5 语言端口）；
- [Web 后端、网络协议与序列化 6 题](tests/bench/web_proto/README.md)：`http_router_parse`、`websocket_frame`、`protobuf_varint`、`toml_config_parse`、`template_render`、`hmac_pbkdf2`（5 语言端口）；
- [数据库与存储检索 6 题](tests/bench/storage/README.md)：`btree_index`、`lsm_compaction`、`bm25_search`、`sql_query_exec`、`consistent_hash`、`wal_log_recovery`（5 语言端口）；
- [系统编程与工具链 6 题](tests/bench/systems/README.md)：`expr_bytecode_vm`、`myers_diff`、`slab_allocator`、`timing_wheel`、`lz4_block_codec`、`utf8_text_norm`（5 语言端口）；
- [图形物理、AI/量化、现代密码与并发流水线 8 题](tests/bench/graphics_ai/README.md)：`raytrace_sphere`、`image_sobel_blur`、`physics_collision`、`mlp_inference`、`kmeans_cluster`、`order_book_match`、`x25519_dh`（5 语言端口），以及 `parallel_mapreduce`（Go / C++ / Rust）；
- [大模型推理、向量检索与音视频编解码 7 题](tests/bench/ai_media/README.md)：`bpe_tokenizer`、`llama_quant_infer`、`hnsw_ann_search`、`qoi_image_codec`、`jpeg_dct_rle`、`audio_biquad_dsp`、`deflate_codec`（5 语言端口）；
- [图计算、指令集仿真、约束求解与 SAT 7 题](tests/bench/graph_emu_solver/README.md)：`gapbs_pagerank`、`gapbs_sssp_dijkstra`、`gapbs_triangle_count`、`riscv32_emulator`、`awfy_deltablue`、`awfy_havlak`、`cdcl_sat_solver`（5 语言端口）；
- [生信比对、空间索引、网络路由、纠删码与 UI/文档/棋类 8 题](tests/bench/domains_ext/README.md)：`smith_waterman`、`bwt_fm_index`、`rtree_geospatial`、`ip_radix_lpm`、`reed_solomon_gf256`、`flexbox_layout`、`markdown_render`、`chess_alphabeta`（5 语言端口）；
- [仿真、后量子密码、Raft 共识与并发引擎 8 题](tests/bench/sim_pqc_conc/README.md)：`des_network_sim`、`lbm_fluid_2d`、`blackscholes_opt`、`mlkem_ntt`、`related_post_gen`、`raft_sim`（5 语言端口），以及 `onebrc_parallel`、`resp_kv_concurrent`（Go / C / C++ / Rust）；
- [现代系统、数值计算、密码学、VM 与 3D BVH 8 题](tests/bench/modern_sys/README.md)：`polybench_cholesky`、`polybench_fdtd_2d`、`blake3_merkle`、`rans_entropy_codec`、`wasm_stack_vm`、`roaring_bitmap_ops`、`dinic_maxflow`、`bvh_ray_mesh`（各提供 Xu / Go / C / C++ / Rust 五语言端口）。

此外，`tests/bench/stdlib/` 提供 15 项确定性标准库效率基准（由 `scripts/bench_stdlib.py` 驱动）：`file_rw`、`filepath_ops`、`io_buffer`、`rand_read`、`strings_io`、`time_rand`，以及覆盖编解码、密码学、同步与正则热路径的 `compress_flate_gzip`、`crypto_aead_kdf`、`crypto_aes_hw`（`#crypto/aes` 硬件 AES-NI / ARMv8 Crypto 路径）、`csv_xml_parse`、`hash_crc32`、`json_codec`、`regexp_match`、`strconv_float`、`sync_rwmutex_map`。
[Osprey 24 题](tests/bench/osprey/README.md) 保持上游原始工作量与 MIT 来源，各题提供 Xu / Go / C / C++ / Rust 端口；C/C++ 主机横测在缺少 Clang/Clang++ 时使用 GCC/G++。

`http_concurrent` 使用 16 个 worker，各执行 200 次自环回 HTTP 请求。
每次请求建立新 TCP 连接，校验响应正文和固定校验和；Xu、Go、C++、Rust 提供对照实现。
Go 使用 `net/http`，Rust 使用标准库线程与最小 HTTP 服务，结果包含连接、调度和协议开销。
Xu 0.13.1 的六平台历史横测包含该负载及其 Go、Rust 对照（当时共 72 项负载，现已扩充至 161 项跨语言负载与 15 项确定性标准库基准）。
[Actions 实测记录](https://github.com/xulang-org/bench/actions/runs/44875498918)
Windows 的临时 TCP 端口会被 `TIME_WAIT` 保留。每次启动该负载前，工具读取实际 IPv4
动态端口范围与 TCP 表，等待足够容纳 3200 次新连接及 1024 个余量；各语言使用同一准入
策略。等待最多 300 秒并单独记录，不计入目标 wall/CPU/RSS，也不修改系统设置。完整
矩阵因此可能包含数分钟的冷却；连接负载与性能阈值保持原值。

`reports/`、曲线和运行产物仅本机保留，不提交。原语言仓库的 `docs/`
评测记录留在原处；需要旧基线时显式传入其路径。
`make compile` 默认要求 `reports/bench_compile.baseline.txt`，可以用
`BENCH_BASELINE=/path/to/baseline.txt` 指定经过校准的基线。

## 测量口径与公平性分组

跨语言测试默认取七次独立进程运行的中位数；可用 `--discard-first`
额外执行并丢弃一次预跑。核对 stdout
后才接受结果。wall time 和 CPU time 来自直接执行的进程。

为避免不同性质的测试项扭曲单线程同构对比，`scripts/format_summary.py` 按以下口径分层统计并输出 `suite_fairness_version` 元数据：
- **单线程同构核心（`core_single_thread`）**：默认主对比口径，剔除并发、微基准防折叠/冷启动项以及标准库哈希链；其中 `aes{128,192,256}_{encrypt,decrypt,key_setup}` 已统一为 Xu / C / C++ / Rust / Go 同构纯软件字节查表实现（`#crypto/aes` 硬件路径单独归入 `tests/bench/stdlib/crypto_aes_hw.xu`）。
- **微基准防折叠（`micro`）**：`fib` 采用显式双基线分支并结合 `loop_sum`、`method_sum` 通过运行时 CLI 参数计数派生迭代/递归上界，防止编译器将跨语言微基准折叠为 `O(1)` 或 `O(log n)`。
- **并发模型显式标注（`concurrency`）**：7 项并发负载在汇总与元数据中区分**同模型对比**（Xu M:N 协作式微协程 vs Go goroutine）与**跨模型参照**（vs Rust `std::thread` / 工作窃取线程池 / C `pthreads` / C++ `std::thread` OS 线程），且不混入单线程核心几何均值。
- **历史已发布快照差异**：Xu `0.18.2` 已发布的跨语言快照（修订早于本轮公平性重构）仍保留原始测量值，在官网看板与摘要中单独标注其 AES 软硬件路径差异、微基准折叠及并发模型差异。

对比两次下载的 CI 横测目录（按 `Xu / 最佳原生对手` 比值变化检测多平台回退）可使用：
```sh
python3 scripts/compare_runs.py --old /path/to/old-run --new /path/to/new-run --threshold 0.15 --min-platforms 2
```

Linux 的 `wait4.ru_maxrss` 会保留启动器在 exec 前的内存峰值，不能直接
当作目标程序的 RSS。Linux 因此另行执行相同命令：原生 C 采样器在目标
exec 完成后、退出前读取该地址空间的 `VmHWM`，并以 `smaps_rollup` 的
当前 RSS 补齐短进程计数。每次 RSS 重跑都核对退出状态；跨语言负载还
要求 stdout/stderr 与计时运行一致。采样器构建及 ptrace 开销不计入
wall/CPU time。Linux 需要可用的 `cc`、`clang` 或 `gcc` 及 ptrace 权限；
采样不可用时失败，不回退到失真的旧数值。此协议记为
`linux-post-exec-vmhwm-v1`，旧 Linux RSS 结果需要重新测量。

macOS 使用 `wait4` 的峰值 RSS，Windows 使用 `PeakWorkingSetSize`。
RSS 描述目标进程本身，不合计子进程；原生负载只允许一次 exec。
实时 RSS 曲线来自计时进程的实际轮询，不用另一次运行的峰值补点。
不同负载的资源范围只用于描述，不能按范围下限判定某语言整体最优。

## 许可

本仓库自有工具、负载与对照实现采用 [Xu Commercial License 1.0](LICENSE) 商业授权协议（个人学习、非商业与评估用途免费；任何商业、企业、生产环境使用及 AI/ML 训练与数据挖掘均需获取书面商业授权，详见 [xulang.org](https://xulang.org)）。第三方材料保留
其原有版权与许可；Benchmarks Game 金标输出的来源、校验值和上游许可见
[golden 说明](tests/bench/game/golden/README.md)。

### 六平台发布门禁与 CI 并行分片

横测的 Linux、macOS、Windows × ARM64/x86_64 六个平台均为必需项；任一平台缺失或不完整时不聚合发布。GitHub Actions 工作流（[`.github/workflows/bench.yml`](.github/workflows/bench.yml)）采用三段式流水线：
1. `build-xu`：六个平台各自只构建一次自举产物编译器并产出 `compiler-identity.json`；
2. `benchmark`：`full` 模式下按运行器配额做 20 并发成本均衡分片（`linux-x64` ×4、`windows-x64` ×4、`windows-arm64` ×4、`linux-arm64` ×3、`macos-x64` ×3、`macos-arm64` ×2，控制 macOS 并发为 5、总并发为 20；`quick`、指定 `benches` 或手动 `shards=1` 时每平台 1 片），通过 `scripts/bench_crosslang.py --shard k/N` 调度；
3. `aggregate`：严格校验同一平台各分片的编译器 SHA-256、工具链版本与 RSS 协议完全一致后无损合回完整的 `benchmark-reports-<platform_id>` 产物及六平台汇总矩阵。

聚合后继续核对六个平台、相同的用例集合、有效 Xu 测量及同一源码提交。失败或缺失的架构不能成为一份成功的完整横测。CPU 时间受系统计时分辨率影响，不以零值单独判定失败。

## 参考文献与致谢

本仓库涉及的学术论文、技术规范与开放标准完整致谢清单见 [REFERENCES.md](REFERENCES.md)（每次正式发布前强制核对并更新）。
