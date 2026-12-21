# Xu Benchmarks & Cross-Language Suite

[English](README.en.md) · [简体中文](README.md)

Standalone repository for Xu benchmarking tools and workloads, covering selected language capabilities, standard library routines, optimization modes, compile times, the Benchmarks Game, Clang gap analysis, resource curves, and stdout golden outputs.

By default, this repository sits alongside `xu` as a sibling directory; you can specify a custom compiler source checkout via `XU_ROOT=/path/to/xu`.
The compiler and standard library continue to be built in the Xu repository, while this repository maintains workloads, peer implementations, and measurement harnesses.
Xu workloads select the product compiler via Xu's hosted seed resolver and compile through a hermetic wrapper. Cross-language comparisons require the corresponding peer toolchains. Runtime parity checks compare the same compiler's default optimization mode against `--no-opt`. Results for these workloads reflect their specific inputs and environments.

Run the following commands from the repository root. Make, Python 3, and Bash are required; `make test` additionally requires `pytest` (which can be installed in a virtual environment via `python3 -m pip install pytest`).
Before compiling Xu workloads, an executable hosted product compiler must be available in `XU_ROOT` (typically `bin/xu`; see the [Xu repository](https://github.com/xulang-org/xu)); listing workloads and running Python tests do not require building Xu first. Cross-language runs execute available peer comparisons based on installed toolchains such as Clang, Clang++, Rust, and Go; missing entries in a report must not be treated as measured results.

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

On Windows, native Python benchmark entry points invoke the same isolated compilation wrapper through Git for Windows Bash, preserving argument boundaries and compiler exit statuses. Install Git for Windows and ensure `python3` inside Bash points to a working Python 3 interpreter. You can run directly from PowerShell:

```powershell
$env:XU_ROOT = (Resolve-Path ../xu).Path
python scripts/bench_opt_levels.py --xu ../xu/bin/xu.exe --quick --check
python scripts/bench_stdlib.py --xu ../xu/bin/xu.exe --iters=7 --discard-first
python -m pytest tests scripts/test_bench_game.py
```

On Windows, Xu compile wall time includes the isolated wrapper overhead. The benchmark driver now binds the compiler child-process tree to a Win32 Job Object (`JobObjectBasicAccountingInformation` and `PeakJobMemoryUsed`) to read aggregated CPU time and peak memory directly from the compiler child-process tree; compile CPU/RSS falls back to `nan` (unavailable) only when the host environment does not support binding a Job Object.
Compiled Xu binaries are still executed directly, and runtime CPU/RSS are collected for the target process.
The RSS column header indicates the actual sampling protocol used. When the compiler provides `--timings`, the report displays per-phase compile durations.
Optimization-mode sampling uses a 60-second timeout before the default-mode baseline is measured, and derives subsequent timeouts from that baseline.
An initial warmup deadlock is recorded as a failed sample, and checks continue across the remaining configurations.
Standard library file I/O workloads return a non-zero exit status if temporary directory creation or file writing fails, preventing error markers from being mistakenly recorded as successful performance samples.

For more workload details, see the [Suite Index](tests/bench/README.md). There are currently 161 registered cross-language workloads (run `make list` for the complete inventory). In addition to core language capabilities, stdlib/cryptography, and the [24 Osprey benchmarks](tests/bench/osprey/README.md), the suite covers the following extended categories:
- 2 stdlib regex hot-path benchmarks: `regexp_log_ops`, `regexp_search_cap` (cross-platform peers against Go stdlib `regexp`, C/C++ `libpcre2-8`, and Rust `regex` crate);
- 5 classic data structures, stream ciphers, and codecs: `avl_tree`, `chacha20_stream`, `huffman_coding`, `json_tokenizer`, `lzw_codec` (5-language ports: Xu / Go / C / C++ / Rust);
- [3 PLB2 benchmarks](tests/bench/plb2/README.md): `plb2_nqueen`, `plb2_sudoku`, `plb2_bedcov` (MIT-derived, 5-language ports: Xu / Go / C / C++ / Rust);
- 2 concurrency scheduling benchmarks: `thread_ring` (Go / C / C++ / Rust), `skynet` (Go / C++ / Rust);
- [5 SciMark2 benchmarks](tests/bench/scimark2/README.md): `scimark_montecarlo`, `scimark_sor`, `scimark_lu`, `scimark_sparse`, `scimark_fft` (NIST numerical kernels, 5-language ports: Xu / Go / C / C++ / Rust; Unix C/C++ automatically links `-lm`);
- [8 AWFY & extended benchmarks](tests/bench/awfy/README.md): `awfy_richards`, `awfy_json_parser`, `brainfuck_vm`, `regex_nfa`, `treap_ops`, `astar_maze`, `levenshtein_dp`, `csv_aggregate` (5-language ports: Xu / Go / C / C++ / Rust);
- [6 web backend, network protocol & serialization benchmarks](tests/bench/web_proto/README.md): `http_router_parse`, `websocket_frame`, `protobuf_varint`, `toml_config_parse`, `template_render`, `hmac_pbkdf2` (5-language ports: Xu / Go / C / C++ / Rust);
- [6 database & storage retrieval benchmarks](tests/bench/storage/README.md): `btree_index`, `lsm_compaction`, `bm25_search`, `sql_query_exec`, `consistent_hash`, `wal_log_recovery` (5-language ports: Xu / Go / C / C++ / Rust);
- [6 systems programming & toolchain benchmarks](tests/bench/systems/README.md): `expr_bytecode_vm`, `myers_diff`, `slab_allocator`, `timing_wheel`, `lz4_block_codec`, `utf8_text_norm` (5-language ports: Xu / Go / C / C++ / Rust);
- [8 graphics/physics, AI/quant, modern cryptography & concurrent pipeline benchmarks](tests/bench/graphics_ai/README.md): `raytrace_sphere`, `image_sobel_blur`, `physics_collision`, `mlp_inference`, `kmeans_cluster`, `order_book_match`, `x25519_dh` (5-language ports: Xu / Go / C / C++ / Rust), plus `parallel_mapreduce` (Go / C++ / Rust);
- [7 LLM inference, vector search & audio/video codec benchmarks](tests/bench/ai_media/README.md): `bpe_tokenizer`, `llama_quant_infer`, `hnsw_ann_search`, `qoi_image_codec`, `jpeg_dct_rle`, `audio_biquad_dsp`, `deflate_codec` (5-language ports: Xu / Go / C / C++ / Rust);
- [7 graph analytics, ISA emulation, constraint solving & SAT benchmarks](tests/bench/graph_emu_solver/README.md): `gapbs_pagerank`, `gapbs_sssp_dijkstra`, `gapbs_triangle_count`, `riscv32_emulator`, `awfy_deltablue`, `awfy_havlak`, `cdcl_sat_solver` (5-language ports: Xu / Go / C / C++ / Rust);
- [8 bioinformatics alignment, spatial indexing, IP routing, erasure coding & UI/doc/board-game benchmarks](tests/bench/domains_ext/README.md): `smith_waterman`, `bwt_fm_index`, `rtree_geospatial`, `ip_radix_lpm`, `reed_solomon_gf256`, `flexbox_layout`, `markdown_render`, `chess_alphabeta` (5-language ports: Xu / Go / C / C++ / Rust);
- [8 simulation, post-quantum cryptography, Raft consensus & concurrent engine benchmarks](tests/bench/sim_pqc_conc/README.md): `des_network_sim`, `lbm_fluid_2d`, `blackscholes_opt`, `mlkem_ntt`, `related_post_gen`, `raft_sim` (5-language ports: Xu / Go / C / C++ / Rust), plus `onebrc_parallel`, `resp_kv_concurrent` (Go / C / C++ / Rust);
- [8 modern systems, numerical computing, cryptography, VM & 3D BVH benchmarks](tests/bench/modern_sys/README.md): `polybench_cholesky`, `polybench_fdtd_2d`, `blake3_merkle`, `rans_entropy_codec`, `wasm_stack_vm`, `roaring_bitmap_ops`, `dinic_maxflow`, `bvh_ray_mesh` (each with 5-language ports: Xu / Go / C / C++ / Rust).

In addition, `tests/bench/stdlib/` provides 15 deterministic standard library efficiency benchmarks (driven by `scripts/bench_stdlib.py`): `file_rw`, `filepath_ops`, `io_buffer`, `rand_read`, `strings_io`, `time_rand`, along with codec, cryptography, synchronization, and regex hot-path suites `compress_flate_gzip`, `crypto_aead_kdf`, `crypto_aes_hw` (`#crypto/aes` hardware AES-NI / ARMv8 Crypto path), `csv_xml_parse`, `hash_crc32`, `json_codec`, `regexp_match`, `strconv_float`, and `sync_rwmutex_map`.
The [24 Osprey benchmarks](tests/bench/osprey/README.md) preserve upstream original workloads and MIT attribution with Xu / Go / C / C++ / Rust ports for each case; C/C++ host comparisons fall back to GCC/G++ when Clang/Clang++ is unavailable.

`http_concurrent` uses 16 workers, each performing 200 self-loopback HTTP requests.
Every request opens a new TCP connection and verifies the response body and a fixed checksum; Xu, Go, C++, and Rust implementations are provided.
Go uses `net/http`, and Rust uses standard-library threads with a minimal HTTP server, so results include connection, scheduling, and protocol overhead.
The Xu 0.13.1 six-platform historical run included this workload and its Go and Rust peers (72 workloads at the time; since expanded to 161 cross-language workloads and 15 deterministic standard library benchmarks).
[Actions run record](https://github.com/xulang-org/bench/actions/runs/44875498918)
On Windows, ephemeral TCP ports are held in `TIME_WAIT`. Before starting this workload, the harness reads the actual IPv4 dynamic port range and TCP table, waiting until capacity is sufficient for 3,200 new connections plus a 1,024-port margin; the same admission policy applies to every language. Wait time is capped at 300 seconds and recorded separately without being counted toward target wall/CPU/RSS, and system settings are never modified. A full matrix run may therefore include several minutes of cooldown; connection loads and performance thresholds remain unchanged.

`reports/`, curves, and run artifacts stay local and are not committed. Benchmark logs under `docs/` in the original language repository remain there; pass an explicit path when an older baseline is needed.
`make compile` defaults to requiring `reports/bench_compile.baseline.txt`; a calibrated baseline can be specified with `BENCH_BASELINE=/path/to/baseline.txt`.

## Measurement Methodology & Fairness Grouping

Cross-language benchmarks default to taking the median of seven independent process runs; `--discard-first` executes and discards one extra warmup run. Results are accepted only after stdout matches the expected output. Wall time and CPU time come from directly executed processes.

To prevent workloads of different natures from skewing single-threaded isomorphic comparisons, `scripts/format_summary.py` stratifies statistics by the following groups and emits `suite_fairness_version` metadata:
- **Single-threaded isomorphic core (`core_single_thread`)**: Default primary comparison group, excluding concurrency workloads, anti-folding/cold-start microbenchmarks, and stdlib hash chains; `aes{128,192,256}_{encrypt,decrypt,key_setup}` are unified to isomorphic pure-software byte-lookup implementations across Xu / C / C++ / Rust / Go (while the `#crypto/aes` hardware path is placed separately in `tests/bench/stdlib/crypto_aes_hw.xu`).
- **Anti-folding microbenchmarks (`micro`)**: `fib` uses an explicit dual-baseline branch, and together with `loop_sum` and `method_sum` derives iteration/recursion bounds from runtime CLI argument counts, preventing compilers from folding cross-language microbenchmarks to `O(1)` or `O(log n)`.
- **Explicit concurrency-model tagging (`concurrency`)**: The 7 concurrency workloads distinguish in summaries and metadata between **same-model comparisons** (Xu M:N cooperative micro-coroutines vs Go goroutines) and **cross-model references** (vs Rust `std::thread` / work-stealing thread pools / C `pthreads` / C++ `std::thread` OS threads), and are excluded from the single-threaded core geometric mean.
- **Historical published snapshot differences**: Published cross-language snapshots for Xu `0.18.2` (taken prior to this fairness refactor) retain their original measurements, with AES software/hardware path differences, microbenchmark folding, and concurrency-model differences annotated separately on the website dashboard and summaries.

To compare two downloaded CI cross-language run directories (detecting multi-platform regressions by `Xu / best native peer` ratio changes), run:
```sh
python3 scripts/compare_runs.py --old /path/to/old-run --new /path/to/new-run --threshold 0.15 --min-platforms 2
```

On Linux, `wait4.ru_maxrss` retains the launcher's pre-`exec` peak memory and cannot be used directly as the target program's RSS. Linux therefore re-runs the exact same command: a native C sampler reads `VmHWM` of the target address space after `exec` completes and before exit, supplementing short-lived processes with current RSS from `smaps_rollup`. Every RSS rerun checks the exit status; cross-language workloads also require `stdout`/`stderr` to match the timed run. Sampler compilation and `ptrace` overhead are excluded from wall/CPU time. Linux requires an available `cc`, `clang`, or `gcc` plus `ptrace` permission; if sampling is unavailable, the run fails rather than falling back to distorted legacy values. This protocol is recorded as `linux-post-exec-vmhwm-v1`, and older Linux RSS results must be re-measured.

macOS uses peak RSS from `wait4`, and Windows uses `PeakWorkingSetSize`.
RSS describes the target process itself without summing child processes; native workloads allow only a single `exec`.
Real-time RSS curves come from live polling of the timed process rather than patching points from a separate run.
Resource ranges across different workloads are descriptive only and cannot be used to judge any language globally optimal based on range lower bounds.


## References & Acknowledgments

See [REFERENCES.md](REFERENCES.md) for the academic papers, technical specifications, and standards cited by this repository (audited and updated before every release).

## License

Original tooling, workloads, and peer implementations in this repository are licensed under the [Xu Commercial License 1.0](LICENSE) (free for personal, non-commercial, and evaluation use; commercial, production, and AI/ML training uses require a separate written commercial license — see [xulang.org](https://xulang.org)). Third-party materials retain their respective copyrights and licenses; sources, checksums, and upstream licenses for Benchmarks Game golden outputs are documented in the [golden README](tests/bench/game/golden/README.md).

### Six-Platform Release Gate & CI Parallel Sharding

All six cross-language platforms — Linux, macOS, and Windows across ARM64/x86_64 — are mandatory; if any platform is missing or incomplete, no release aggregate is published. The GitHub Actions workflow ([`.github/workflows/bench.yml`](.github/workflows/bench.yml)) uses a three-stage pipeline:
1. `build-xu`: Each of the six platforms builds the bootstrapped product compiler once and emits `compiler-identity.json`;
2. `benchmark`: In `full` mode, runs are balanced into 20 concurrent cost-equalized shards matching runner quotas (`linux-x64` ×4, `windows-x64` ×4, `windows-arm64` ×4, `linux-arm64` ×3, `macos-x64` ×3, `macos-arm64` ×2, capping macOS concurrency at 5 and total concurrency at 20; `quick`, explicit `benches`, or manual `shards=1` uses 1 shard per platform), dispatched via `scripts/bench_crosslang.py --shard k/N`;
3. `aggregate`: Strictly verifies that all shards on the same platform share identical compiler SHA-256, toolchain versions, and RSS protocols before losslessly merging them into complete `benchmark-reports-<platform_id>` artifacts and the six-platform summary matrix.

Post-aggregation checks further verify all six platforms, identical benchmark sets, valid Xu measurements, and the same source commit. A failed or missing architecture cannot constitute a valid complete cross-language run. Because CPU time is affected by system timer resolution, zero values alone do not trigger failure.
