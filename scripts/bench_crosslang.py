#!/usr/bin/env python3
"""Language-capability efficiency suite: Xu vs Go / C / C++ / Rust.

Same algorithm, same integer width (i64), while-counted loops, locked stdout.
Not SPECcpu. Ports live in tests/bench/cross/; Xu sources in tests/bench/*.xu.

Method (plb2-style): whole-program wall time; same algorithm (not peak golf);
report best + median wall, median peak RSS + CPU (user+sys); ratios use median.
Also report on-disk binary size (not stripped) with Xu/peer ratios.
Optional --discard-first drops cold run.

Usage:
  python3 scripts/bench_crosslang.py --out /tmp/xu_cross.txt
  python3 scripts/bench_crosslang.py --out /tmp/xu_cross.txt --benches=loop_sum,fib
  python3 scripts/bench_crosslang.py --out /tmp/xu_cross.txt --discard-first
  python3 scripts/bench_crosslang.py --list
"""
from __future__ import annotations

import argparse
import functools
import json
import os
import platform
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass
from pathlib import Path

if sys.platform == "win32":
    # Rewrapping an existing buffer gives two streams ownership of the same
    # descriptor and closes pytest's capture buffer when either is collected.
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bench_rusage import (  # noqa: E402
    peak_rss_method,
    run_one,
    sparkline,
    write_curve_csv,
    write_rss_svg,
)
from bench_network import wait_for_loopback_capacity

BENCH_ROOT = Path(__file__).resolve().parents[1]
xu_env = os.environ.get("XU_ROOT")
if xu_env and (Path(xu_env) / "scripts").is_dir():
    ROOT = Path(xu_env).expanduser().resolve()
elif (BENCH_ROOT.parent / "xu").is_dir():
    ROOT = (BENCH_ROOT.parent / "xu").resolve()
else:
    ROOT = Path(xu_env or BENCH_ROOT.parent / "xu").expanduser().resolve()
os.environ["XU_ROOT"] = str(ROOT)

sys.path.insert(0, str(ROOT / "scripts"))
from product_compiler import (
    resolve_product_compiler as resolve_hosted_compiler,
    product_compile_argv,
    product_compile_env,
)
CROSS = BENCH_ROOT / "tests" / "bench" / "cross"
PRODUCT_XU = ROOT / "bin" / "xu"
HOST_SEED_RESOLVER = ROOT / "scripts" / "xu_host_seed.sh"
PRODUCT_RUNNER = ROOT / "scripts" / "run_product_compiler.sh"
# Keep the canonical names visible to the boundary checker and to downstream
# benchmark tooling; both names intentionally point at the same wrapper.
PRODUCT_COMPILER_RUNNER = PRODUCT_RUNNER

LANE = "product"

RUN_ITERS = 7
COMPILE_ITERS = 5

# The cross-language comparison is deliberately profile-complete for the
# native AOT compilers.  An optimisation result is meaningful only when the
# corresponding Xu, Clang and rustc levels are present in the same report.
XU_LEVELS = (
    (1, "Xu", [], "prod"),
)
C_LEVELS = (
    (1, "clang -O1", ["-O1"], "o1"),
    (2, "clang -O2", ["-O2"], "o2"),
    (3, "clang -O3", ["-O3"], "o3"),
)
CXX_LEVELS = (
    (1, "clang++ -O1", ["-O1"], "o1"),
    (2, "clang++ -O2", ["-O2"], "o2"),
    (3, "clang++ -O3", ["-O3"], "o3"),
)
RUST_LEVELS = (
    (1, "rustc -O1", ["-C", "opt-level=1"], "o1"),
    (2, "rustc -O2", ["-C", "opt-level=2"], "o2"),
    (3, "rustc -O3", ["-C", "opt-level=3"], "o3"),
)
XU_BASE = "Xu"


def c_profiles(compiler: str) -> tuple:
    """Keep C optimization levels comparable without relabelling GCC as Clang."""
    return tuple((level, f"{compiler} -O{level}", list(flags), tag)
                 for level, _label, flags, tag in C_LEVELS)


def cxx_profiles(compiler: str) -> tuple:
    """Keep C++ optimization levels comparable without relabelling g++ as clang++."""
    return tuple((level, f"{compiler} -O{level}", list(flags), tag)
                 for level, _label, flags, tag in CXX_LEVELS)


def c_link_flags() -> list[str]:
    """Link libm and pthreads on POSIX platforms for C math and concurrency workloads."""
    return ["-lm", "-pthread"] if sys.platform != "win32" else []


def cxx_link_flags(bench_name: str = "") -> list[str]:
    """Link libm and pthreads on POSIX, or ws2_32 on Windows for socket workloads."""
    if sys.platform == "win32":
        return ["-lws2_32"] if bench_name == "http_concurrent" else []
    return ["-lm", "-pthread"]


def cxx_platform_flags() -> list[str]:
    """Allow Clang++ on Windows runners paired with newer MSVC STL headers."""
    return ["-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH"] if sys.platform == "win32" else []


PCRE2_BENCHES = frozenset({"regexp_log_ops", "regexp_search_cap"})
CARGO_REGEX_BENCHES = frozenset({"regexp_log_ops", "regexp_search_cap"})
CARGO_REGEX_MANIFEST = CROSS / "cargo_regex" / "Cargo.toml"
CARGO_PEER_HELPER = BENCH_ROOT / "scripts" / "build_cargo_peer.py"


@functools.lru_cache(maxsize=1)
def pcre2_compile_flags() -> tuple[list[str], list[str]] | None:
    """Resolve C compiler and linker flags for libpcre2-8, or None if unavailable."""
    env_cf = os.environ.get("PCRE2_CFLAGS")
    env_ld = os.environ.get("PCRE2_LDFLAGS")
    if env_cf is not None or env_ld is not None:
        cf = shlex.split(env_cf or "")
        ld = shlex.split(env_ld or "")
        if ld or cf:
            return cf, ld

    pkg_cfg = shutil.which("pkg-config")
    if pkg_cfg:
        cf_p = run([pkg_cfg, "--cflags", "libpcre2-8"])
        ld_p = run([pkg_cfg, "--libs", "libpcre2-8"])
        if cf_p.returncode == 0 and ld_p.returncode == 0 and ld_p.stdout.strip():
            return shlex.split(cf_p.stdout), shlex.split(ld_p.stdout)

    p2cfg = shutil.which("pcre2-config")
    if p2cfg:
        cf_p = run([p2cfg, "--cflags"])
        ld_p = run([p2cfg, "--libs8"])
        if cf_p.returncode == 0 and ld_p.returncode == 0 and ld_p.stdout.strip():
            return shlex.split(cf_p.stdout), shlex.split(ld_p.stdout)

    if sys.platform == "darwin":
        for prefix in (Path("/opt/homebrew/opt/pcre2"), Path("/usr/local/opt/pcre2")):
            if (prefix / "include" / "pcre2.h").is_file() and (prefix / "lib").is_dir():
                return [f"-I{prefix / 'include'}"], [f"-L{prefix / 'lib'}", "-lpcre2-8"]
    elif sys.platform.startswith("linux"):
        if Path("/usr/include/pcre2.h").is_file() or Path("/usr/local/include/pcre2.h").is_file():
            return [], ["-lpcre2-8"]
    return None


def has_cargo_for(rustc_bin: str | None = None) -> bool:
    if rustc_bin:
        sibling = Path(rustc_bin).parent / ("cargo.exe" if sys.platform == "win32" else "cargo")
        if sibling.is_file():
            return True
    return shutil.which("cargo") is not None


def c_compile_argv(
    c_name: str,
    src: Path,
    flags: list[str],
    out: Path,
    *,
    clang_arch_flags: list[str] | None = None,
) -> list[str] | None:
    cf: list[str] = list(cxx_platform_flags())
    ld = list(c_link_flags())
    if src.stem in PCRE2_BENCHES:
        resolved = pcre2_compile_flags()
        if resolved is None:
            return None
        p_cf, p_ld = resolved
        cf.extend(p_cf)
        ld.extend(p_ld)
    return [c_name, *(clang_arch_flags or []), *flags, *cf, "-o", str(out), str(src), *ld]


def cxx_compile_argv(
    cxx_name: str,
    src: Path,
    flags: list[str],
    out: Path,
    *,
    clang_arch_flags: list[str] | None = None,
) -> list[str] | None:
    cf: list[str] = list(cxx_platform_flags())
    ld = list(cxx_link_flags(src.stem))
    if src.stem in PCRE2_BENCHES:
        resolved = pcre2_compile_flags()
        if resolved is None:
            return None
        p_cf, p_ld = resolved
        cf.extend(p_cf)
        ld.extend(p_ld)
    return [cxx_name, "-std=c++20", *(clang_arch_flags or []), *flags, *cf, "-o", str(out), str(src), *ld]


def cargo_rust_compile_argv(
    rustc_bin: str | None,
    src: Path,
    opt: int,
    out: Path,
    *,
    target_dir: Path | None = None,
) -> list[str] | None:
    if not has_cargo_for(rustc_bin):
        return None
    prof = f"o{max(0, min(3, opt))}"
    tdir = target_dir or (out.parent / "cargo_regex_target")
    argv = [
        sys.executable,
        str(CARGO_PEER_HELPER),
        "--manifest",
        str(CARGO_REGEX_MANIFEST),
        "--target-dir",
        str(tdir),
        "--profile",
        prof,
        "--bin",
        src.stem,
        "--out",
        str(out),
    ]
    if rustc_bin:
        argv.extend(["--rustc-bin", rustc_bin])
    return argv


def select_c_compiler(explicit: str | None, target: str | None) -> str:
    # Apple cross-target flags require Clang; host builds may use GCC.
    name = explicit or ("clang" if target or which("clang") else "gcc")
    if target and name != "clang":
        raise SystemExit("--xu-target requires --cc=clang")
    if explicit and not which(name):
        raise SystemExit(f"requested C compiler unavailable: {name}")
    return name


def select_cxx_compiler(explicit: str | None, target: str | None) -> str:
    # Apple cross-target flags require Clang++; host builds may use g++.
    name = explicit or ("clang++" if target or which("clang++") else "g++")
    if target and name != "clang++":
        raise SystemExit("--xu-target requires --cxx=clang++")
    if explicit and not which(name):
        raise SystemExit(f"requested C++ compiler unavailable: {name}")
    return name


def median(xs: list[float]) -> float:
    s = sorted(xs)
    n = len(s)
    if n == 0:
        raise ValueError("empty samples")
    mid = n // 2
    if n % 2:
        return s[mid]
    return (s[mid - 1] + s[mid]) / 2


def resolve_product_compiler(explicit: str | None) -> Path:
    return resolve_hosted_compiler(explicit)


# Stable seam name shared with the other product benchmark drivers.
resolve_product_xu = resolve_product_compiler


@dataclass(frozen=True)
class RunStats:
    best_s: float
    med_s: float
    med_rss_mib: float
    max_rss_mib: float
    med_cpu_s: float
    stdout: str
    # curve from the sample whose wall is closest to median
    rss_curve: tuple[tuple[float, float], ...] = ()
    iters: int = 0


@dataclass(frozen=True)
class Bench:
    name: str
    expect: str
    face: str
    langs: tuple[str, ...]
    xu_opt_matrix: bool = False
    loopback_connections: int = 0


CORE = ("go", "c", "cpp", "rs")
APPLE_CRYPTO = CORE
STDLIB_REGEX = CORE

BENCHES: list[Bench] = [
    Bench("startup", "", "进程启动/空 main", CORE),
    Bench("loop_sum", "25574942656\n", "整数循环", CORE, xu_opt_matrix=True),
    Bench("fib", "5702887\n", "递归调用", CORE, xu_opt_matrix=True),
    Bench("nested_loop", "32572980224\n", "嵌套循环", CORE),
    Bench("method_sum", "28000000\n", "结构体方法", CORE),
    Bench("f64_sum", "10229901696\n", "f64 算术", CORE),
    Bench("matmul", "4092083497262\n", "嵌套循环+数组下标(i64 matmul)", CORE),
    Bench("string_build", "52500000\n1000000\n", "字符串增长/扫描", CORE),
    Bench("string_repeat", "473812500\n", "字符串重复(独立结果与倍增复制)", CORE),
    Bench("array_ops", "7000000\n", "数组增长/索引", CORE),
    Bench("file_roundtrip", "6240\n", "文件写入+读取（32 × 512KiB）", CORE),
    Bench("sort_lcg", "8588477465\n", "stdlib 排序", CORE),
    Bench(
        "algorithm_search",
        "393215066828\n",
        "stdlib 二分查找",
        CORE,
        xu_opt_matrix=True,
    ),
    Bench(
        "math_bits",
        "-8160978732932967136\n",
        "stdlib 位运算（硬件指令）",
        CORE,
        xu_opt_matrix=True,
    ),
    Bench("sha256_chain", "131ea75bef251e81744c71ecb216e3d799e00c26c52677d19c9d026d6b6fa5aa\n", "哈希计算", APPLE_CRYPTO),
    Bench(
        "chan_ping",
        "124999750000\n",
        "channel/调度",
        ("go", "cpp", "rs"),
    ),
    Bench(
        "http_concurrent",
        "3200\n35945209188\n",
        "HTTP 高并发吞吐(自环回,16 并发 x 200 请求)",
        ("go", "cpp", "rs"),
        loopback_connections=3200,
    ),
    Bench("map_ops", "20000100000\n", "哈希表插入/查找", CORE),
    Bench("iface_sum", "20000000\n", "接口动态派发", CORE),
    Bench("match_sum", "228000000\n24000000\n", "密集 match/switch", CORE, xu_opt_matrix=True),
    Bench("fn_val_sum", "36000000\n", "函数值间接调用", CORE),
    Bench("copy_bytes", "536346624\n", "块拷贝 LoadIndex/StoreIndex", CORE),
    Bench("sroa_vec3", "537600000\n", "AoS f64 字段归约", CORE),
    Bench("scan_dep", "2378880\n", "进位依赖链 prefix-add", CORE),
    Bench("chase_index", "54272\n", "数据相关下标追逐", CORE),
    Bench("sieve_primes", "148933\n142913828922\n", "埃氏素数筛法(连续内存写入)", CORE),
    Bench("crc32_iso", "38153323000\n", "CRC32 数据流校验和吞吐", CORE),
    Bench("builder", "5250000\n100000\n", "字符串构建器(动态扩容与视图遍历)", CORE),
    Bench("byte_view", "40\n100000\n", "字符串切片视图(子串与字节搜索)", CORE),
    Bench("strings_io", "188165000\n", "字符串综合处理(repeat/split/join/cursor)", CORE),
    Bench("string_count", "5844359\n", "短串字节计数(动态输入/目标,100万次)", CORE),
    Bench("heap_priority", "144699053\n", "二叉堆优先队列(30万次下沉上浮)", CORE),
    Bench("hex_codec", "42600164\n", "十六进制编解码(2.5万次查表流)", CORE),
    Bench("base64_codec", "14910164\n", "Base64编解码(1.5万次协议流)", CORE),
    Bench("ring_buffer", "855584727\n", "双端环形缓冲区(500万次动态扩容)", CORE),
    Bench("md5_chain", "f0bab2b4771e3638b3c031a6e0a5ca52\n", "MD5链式消息摘要(10万轮散列)", APPLE_CRYPTO),
    Bench("quicksort_hoare", "895282358\n", "Hoare双指针快速排序(50万元素递归分区)", CORE),
    Bench("lru_cache", "455153392\n", "LRU缓存机制(250万次Get/Put与链表淘汰)", CORE),
    Bench("bloom_filter", "175597838\n", "布隆过滤器(100万位位图与200万次查验)", CORE),
    Bench('aes128_encrypt', '8a2a156f9b87fd7576be4a13c3e41c5d\n', 'AES软件 128 encrypt', CORE, xu_opt_matrix=True),
    Bench('aes128_decrypt', '11f9740af24d70e78f50b5b407664176\n', 'AES软件 128 decrypt', CORE, xu_opt_matrix=True),
    Bench('aes128_key_setup', '1087987\n', 'AES软件 128 key_setup', CORE, xu_opt_matrix=True),
    Bench('aes192_encrypt', '027a490ebdb3ccf2dd1057d638e293c2\n', 'AES软件 192 encrypt', CORE, xu_opt_matrix=True),
    Bench('aes192_decrypt', '6ed8119f2abe0dc846d74d24cc426801\n', 'AES软件 192 decrypt', CORE, xu_opt_matrix=True),
    Bench('aes192_key_setup', '1319771\n', 'AES软件 192 key_setup', CORE, xu_opt_matrix=True),
    Bench('aes256_encrypt', '05e02782a54c19f76b3397c6e5855a6c\n', 'AES软件 256 encrypt', CORE, xu_opt_matrix=True),
    Bench('aes256_decrypt', '4b1a2e40a8a6ad8761b3a6fca8719ee5\n', 'AES软件 256 decrypt', CORE, xu_opt_matrix=True),
    Bench('aes256_key_setup', '1033425\n', 'AES软件 256 key_setup', CORE, xu_opt_matrix=True),
    # Osprey original algorithms/workloads (MIT); tests/bench/osprey/README.md.
    Bench('ackermann', '8189\n', 'Osprey: Ackermann-Peter function ack(3,10) — deep non-tail recursion', CORE),
    Bench('osprey_binarytrees', '19659600\n', 'Osprey: 1200 owning binary trees of depth 13; build then check (16383 nodes each)', CORE),
    Bench('coins', '116727\n', 'Osprey: Count ways to make 600 from coins [1,5,10,25,50] — combinatorial recursion (SICP)', CORE),
    Bench('collatz', '10753840\n', 'Osprey: Sum of Collatz (3n+1) stopping times over 1..100000 — integer division n/2 in deep recursion', CORE),
    Bench('osprey_coprime', '2433175\n', 'Osprey: Count coprime pairs in a 2000x2000 grid — nested iteration + Euclidean gcd', CORE),
    Bench('digitsum', '55000002\n', 'Osprey: Sum of decimal digit-sums over 1..2000000 — integer division n/10 and modulo', CORE),
    Bench('expr_tree', '900720437\n', 'Osprey: 10 owning expression trees of depth 14; build then modular-evaluate', CORE),
    Bench('factorial_mod', '682498929\n', 'Osprey: Product 1..10,000,000 mod 1000000007 — multiplication-heavy fold', CORE),
    Bench('osprey_fib', '9227465\n', 'Osprey: Naive recursive Fibonacci, fib(35) — function-call & recursion overhead', CORE),
    Bench('gcd_sum', '7201567\n', 'Osprey: Sum of gcd(i,1234567) for i in 1..1999999 — Euclidean recursion, modulo heavy', CORE),
    Bench('hanoi', '33554431\n', 'Osprey: Towers of Hanoi move count (n=25) — exponential double recursion', CORE),
    Bench('isqrt', '666167500\n', "Osprey: Sum of integer square roots over 1..1000000 — Newton's method, integer division heavy", CORE),
    Bench('josephus', '1400177\n', 'Osprey: Josephus survivor index (n=10,000,000, k=7) — modular iteration', CORE),
    Bench('osprey_listops', '15992435\n', 'Osprey: 8 growable vectors x 4000 integers; recursive sum and count-below traversals', CORE),
    Bench('merge_sort', '563434287\n', 'Osprey: 8 x 2000 values; alternating split, recursive merge sort with fresh vectors; rank checksum', CORE),
    Bench('mutual_recursion', '64999\n', 'Osprey: Mutually recursive parity of i%1000, 1 <= i < 130000', CORE),
    Bench('osprey_nestedloop', '255643180\n', 'Osprey: Triple-nested loop 250^3 accumulating (i*j*k) mod 1000000007 — nested iteration', CORE),
    Bench('pascal', '20058300\n', 'Osprey: Binomial C(27,13) via naive un-memoised Pascal recursion — exponential recursion', CORE),
    Bench('powmod', '980475159\n', 'Osprey: Sum i^20 mod 1000000007, 1 <= i < 1000000; twenty modular multiplies', CORE),
    Bench('osprey_primes', '17984\n', 'Osprey: Count primes below 200000 by trial division — integer modulo in a hot loop', CORE),
    Bench('osprey_quicksort', '563434287\n', 'Osprey: 8 x 2000 values; first-element pivot, two partition passes, fresh vectors; rank checksum', CORE),
    Bench('tak', '9\n', 'Osprey: Takeuchi function tak(32,16,8) — heavy ternary self-recursion', CORE),
    Bench('osprey_textstats', '1574956\n', 'Osprey: 200000 tokens, 8 words; length + contains(o) + startsWith(t)', CORE),
    Bench('word_frequency', '900036\n', 'Osprey: 200000 tokens, 8 words; string-keyed frequency map, weighted counts', CORE),
    Bench("avl_tree", "657632476\n", "AVL 平衡二叉树(8万插入+30万查找)", CORE),
    Bench("chacha20_stream", "1354950752\n", "ChaCha20 流密码块生成(3万块)", CORE),
    Bench("huffman_coding", "42194116\n", "Huffman 编码建树与位流编解码(50轮)", CORE),
    Bench("json_tokenizer", "3498070\n", "JSON 词法扫描器(1000轮)", CORE),
    Bench("lzw_codec", "1265119\n", "LZW 压缩与解压(LSB 8-bit, 2500轮)", CORE),
    Bench("plb2_nqueen", "2279184\n", "PLB2: 15 皇后位运算迭代回溯", CORE),
    Bench("plb2_sudoku", "76429265\n", "PLB2: kudoku 精确覆盖数独求解(10题×20轮)", CORE),
    Bench("plb2_bedcov", "20405663\n25513653603\n", "PLB2: 隐式区间树重叠统计(20万×20万)", CORE),
    Bench("thread_ring", "407\n", "并发令牌环(503协程×10万次传递)", ("go", "c", "cpp", "rs")),
    Bench("skynet", "999000\n", "并发10叉树扇出汇总(2轮×1111任务)", ("go", "cpp", "rs")),
    Bench("scimark_montecarlo", "3926586\n", "SciMark2: 蒙特卡洛圆周率采样(500万次)", CORE),
    Bench("scimark_sor", "5088322\n", "SciMark2: 100×100 二维 SOR 超松弛(500轮)", CORE),
    Bench("scimark_lu", "15237382\n", "SciMark2: 100×100 稠密矩阵部分主元 LU 分解(30轮)", CORE),
    Bench("scimark_sparse", "12396499\n", "SciMark2: CSR 稀疏矩阵向量乘(10000阶×500轮)", CORE),
    Bench("scimark_fft", "2079250\n", "SciMark2: 1024点 Radix-2 复数正逆 FFT(200轮)", CORE),
    Bench("awfy_richards", "1162300\n464850\n", "AWFY: OS 任务调度器模拟(6任务×50轮)", CORE),
    Bench("awfy_json_parser", "329600\n588731237\n", "AWFY: 递归下降完整 JSON AST 解析(400轮)", CORE),
    Bench("brainfuck_vm", "186\n6000\n", "Brainfuck 字节码虚拟机(4轮×~518万步)", CORE),
    Bench("regex_nfa", "17230\n186585093\n", "Thompson NFA 正则引擎(6000行×6模式)", CORE),
    Bench("treap_ops", "17134\n436917351\n22203\n", "无旋转分裂合并 Treap 树堆(12万次混合操作)", CORE),
    Bench("astar_maze", "11142\n988916597\n", "81×81 迷宫最短路 A* 搜索(60张迷宫)", CORE),
    Bench("levenshtein_dp", "49141\n889616294\n", "Levenshtein 编辑距离双行 DP(400对序列)", CORE),
    Bench("csv_aggregate", "1000000\n380078855\n", "十万行 CSV 定点解析与哈希聚合(10轮)", CORE),
    Bench("http_router_parse", "106000\n493970096\n", "HTTP/1.1 请求解析与 Trie 动态路由(12万次)", CORE),
    Bench("websocket_frame", "16882560\n995067448\n", "WebSocket 帧编解码与掩码异或(80帧×180轮)", CORE),
    Bench("protobuf_varint", "8738912\n198544933\n", "Protobuf Varint/ZigZag 二进制 RPC 编解码(20万条)", CORE),
    Bench("toml_config_parse", "336000\n82034545\n", "TOML 多节配置文件词法解析(48节×1000轮)", CORE),
    Bench("template_render", "11585000\n816359811\n", "HTML 模板字节码编译与 XSS 转义渲染(1万页)", CORE),
    Bench("hmac_pbkdf2", "280\nf88ff7eadf3c76f6a2d3098ac8740bffb1fc75bf364f984233c86d1659bed2ec\n", "HMAC-SHA256 与 PBKDF2 密钥派生(80 KDF + 200 HMAC)", CORE),
    Bench("btree_index", "156642\n923128089\n", "Order-32 B+ 树索引(8万插+12万查+2千范围扫描)", CORE),
    Bench("lsm_compaction", "210492\n473464819\n", "LSM-Tree 刷盘、多路堆归并压缩与 SSTable 查询(4轮)", CORE),
    Bench("bm25_search", "20000\n285545384\n", "CSR 倒排索引与定点 BM25 Top-10 检索(6000文档×2000查询)", CORE),
    Bench("sql_query_exec", "1053790\n365717875\n", "列式表过滤、Hash Join、GROUP BY 与排序聚合(16轮×20万行)", CORE),
    Bench("consistent_hash", "61873\n601893444\n", "虚拟节点一致性哈希环路由与4次拓扑扩缩容迁移", CORE),
    Bench("wal_log_recovery", "119984\n241048890\n", "二进制 WAL 日志 CRC-32 校验、尾截断恢复与 KV 重放(40段)", CORE),
    Bench("expr_bytecode_vm", "5488000\n628681581\n", "表达式词法/递归下降编译与栈字节码虚拟机(16式×160轮×100次)", CORE),
    Bench("myers_diff", "35144\n450000758\n", "Myers O(ND) 最短编辑脚本回溯与差异重构(1200对序列)", CORE),
    Bench("slab_allocator", "300032\n352385751\n", "分级 Slab 内存分配器、侵入式空闲链表与整页回收(60万次)", CORE),
    Bench("timing_wheel", "479931\n463812537\n", "双层层级时间轮调度器、级联下沉与 O(1) 取消(16万滴答)", CORE),
    Bench("lz4_block_codec", "609348\n141693848\n", "LZ4 块级哈希匹配无损压缩与重叠拷贝解压(24×32KiB×4轮)", CORE),
    Bench("utf8_text_norm", "2339280\n538177438\n", "多语种 UTF-8 严格校验解码、大小写/全角折叠与空白规整(40轮)", CORE),
    Bench("raytrace_sphere", "67051\n1054947\n", "3D 球体光线追踪、阴影射线与3层镜面反射(320×240)", CORE),
    Bench("image_sobel_blur", "347022\n56665161\n", "512×512 图像 3×3 高斯模糊与 Sobel 边缘检测流水线(6轮)", CORE),
    Bench("physics_collision", "5806\n207742175\n", "2D 空间哈希广相与定点弹性碰撞物理仿真(512刚体×500步)", CORE),
    Bench("mlp_inference", "8065\n3467\n", "3层稠密神经网络 MLP 前向推理与 ReLU/Argmax(64→128→64→16×2000)", CORE),
    Bench("kmeans_cluster", "267395148\n88966\n", "8维 K-Means 聚类迭代(8192点×16簇×25轮)", CORE),
    Bench("order_book_match", "161133\n760872136\n", "金融限价订单簿价格-时间优先撮合与 O(1) 撤单(25万事件)", CORE),
    Bench("x25519_dh", "100\nb1a5a73158904c020866c13939dd7e1aa26852ee1d2609c92e5a8f1debe2150a\n", "RFC 7748 Curve25519 / X25519 蒙哥马利阶梯密钥交换(100轮)", CORE),
    Bench("parallel_mapreduce", "8388608\n317365354\n", "8 Worker 并发 MapReduce 通道扇出/归约流水线(64分片×13万条)", ("go", "cpp", "rs")),
    Bench("regexp_log_ops", "346800\n5826000\n", "标准库正则日志提取、切分与分组替换(1200轮×36行)", STDLIB_REGEX),
    Bench("regexp_search_cap", "140000\n1868800\n", "标准库正则大文本预过滤、多组捕获与Unicode匹配", STDLIB_REGEX),
    # Batch H: AI Infrastructure & Media/Signal Codecs
    Bench("bpe_tokenizer", "191237\n180258383\n", "BPE 字节对分词合并编码与无损解码(120轮×2KiB)", CORE),
    Bench("llama_quant_infer", "10362\n150328\n", "Q8 量化 Transformer 分组反量化、RoPE 与自回归推理(16×32步)", CORE),
    Bench("hnsw_ann_search", "228564\n406714241\n", "4层 HNSW 16维向量图构建与 Top-8 近邻检索(2048点×1600查)", CORE),
    Bench("qoi_image_codec", "3131504\n29718156\n", "QOI 无损 RGBA 图像编解码与全像素往返校验(256×256×16轮)", CORE),
    Bench("jpeg_dct_rle", "171504\n118018740\n", "JPEG 8×8 整数 2D-DCT、量化、ZigZag RLE 与 IDCT 重建(16轮)", CORE),
    Bench("audio_biquad_dsp", "54117\n2803\n", "4级双二阶 Biquad IIR + 16抽头 FIR 立体声音频滤波(384帧)", CORE),
    Bench("deflate_codec", "3492121\n340499023\n", "RFC 1951 LZ77 哈希链与静态 Huffman 位流编解码校验(64×16KiB)", CORE),
    # Batch I: Graph Analytics (GAPBS), CPU Emulator, AWFY & CDCL SAT
    Bench("gapbs_pagerank", "3528\n317195\n", "GAPBS CSR 稀疏图 Pull PageRank 收敛(8192点×9.8万边×150轮)", CORE),
    Bench("gapbs_sssp_dijkstra", "131024\n26439295\n", "GAPBS 二叉堆 Dijkstra 最短路(8192点×6.5万边×16源)", CORE),
    Bench("gapbs_triangle_count", "5112\n685488521\n", "GAPBS 度定向 CSR 三角形计数(4096点×6.5万边×24轮)", CORE),
    Bench("riscv32_emulator", "3373353\n1549638081\n", "RISC-V RV32I 32位模拟器执行汇编排序校验程序(~337万条指令)", CORE),
    Bench("awfy_deltablue", "1236240\n51623878\n", "AWFY DeltaBlue 增量数据流约束求解器(120轮)", CORE),
    Bench("awfy_havlak", "9000\n796690383\n", "AWFY Havlak 控制流图 DFS 与并查集循环识别(500轮)", CORE),
    Bench("cdcl_sat_solver", "161\n795543768\n", "CDCL SAT 布尔可满足性求解器(2-WL+1-UIP学习, 480例)", CORE),
    Bench("smith_waterman", "62203\n905889360\n", "Gotoh 仿射空位 Smith-Waterman DNA 局部序列比对(120对x256)", CORE),
    Bench("bwt_fm_index", "9642\n415688866\n", "BWT 后缀数组 + 采样 Occ 表 FM-Index 基因检索(16KB/4万次)", CORE),
    Bench("rtree_geospatial", "31689\n821753151\n", "二维 R-Tree 空间索引构建、窗口相交与 Top-4 最近邻检索(1万框)", CORE),
    Bench("ip_radix_lpm", "399469\n68940476\n", "IPv4 CIDR 二叉基数树最长前缀匹配路由表查找与动态更新(40万次)", CORE),
    Bench("reed_solomon_gf256", "1310720\n448704611\n", "RS(14,10) GF(2^8) 纠删码编码、矩阵求逆与4路容错重建(64条带)", CORE),
    Bench("flexbox_layout", "491520\n124621035\n", "Q8 定点 CSS Flexbox 两阶段布局引擎(1024节点x480帧)", CORE),
    Bench("markdown_render", "2051480\n887700259\n", "CommonMark 子集 Markdown 解析与 HTML 转义渲染(32KiB x 40轮)", CORE),
    Bench("chess_alphabeta", "84912\n535339851\n", "国际象棋 Alpha-Beta 搜索(深4) + 静态搜索与 Zobrist 置换表(6局)", CORE),
    Bench("des_network_sim", "65000\n298690068\n", "二叉堆离散事件网络分组交换仿真(32节点网格/65000包)", CORE),
    Bench("lbm_fluid_2d", "811284\n795227\n", "D2Q9 BGK 格子玻尔兹曼流体仿真(64x64/圆柱绕流x140步)", CORE),
    Bench("blackscholes_opt", "48954\n36727\n", "Black-Scholes 期权定价(纯代数Horner exp/ln + CNDF, 25万例)", CORE),
    Bench("mlkem_ntt", "1022805277\n192364152\n", "NIST ML-KEM Z_3329[X]/(X^256+1) NTT/INTT 与 k=3 矩阵乘(800轮)", CORE),
    Bench("related_post_gen", "20000\n919640609\n", "Zipf 标签倒排索引与 Top-5 相关文章共现推荐(4000篇x96标签)", CORE),
    Bench("raft_sim", "13915\n251318448\n", "5节点 Raft 一致性选举/复制/法定提交与周期分区仿真(24000 ticks)", CORE),
    Bench("onebrc_parallel", "3145728\n516057439\n", "1BRC 启发 8-worker 并发气象行解析与站点聚合(64分片/314万行)", ("go", "c", "cpp", "rs")),
    Bench("resp_kv_concurrent", "1310720\n319053305\n", "8-worker 并发 Redis RESP2 协议解析、KV 执行与响应序列化(131万次)", ("go", "c", "cpp", "rs")),
    # Batch L: PolyBench, BLAKE3, rANS, Wasm VM, Roaring Bitmaps, Dinic Max-Flow & 3D BVH (Xu / Go / C / C++ / Rust)
    Bench("polybench_cholesky", "1584056\n662382\n", "PolyBench: 160阶 SPD 矩阵 Cholesky 分解与前后代三角求解(30轮)", CORE),
    Bench("polybench_fdtd_2d", "1320097\n1455868\n", "PolyBench: 128×128 二维 Maxwell FDTD 电磁波耦合差分模板(180步)", CORE),
    Bench("blake3_merkle", "1920\n8a4483cf130be072ff19f37abf6c1a68c8f38a8ef93f2b376bad743685f1ab7b\n", "BLAKE3 1KiB 分块压缩与二叉 Merkle 树哈希(60轮×32KiB)", CORE),
    Bench("rans_entropy_codec", "903770\n369438019\n", "32位查表式 rANS 非对称数字系统熵编码与无损解码(20轮×64K符号)", CORE),
    Bench("wasm_stack_vm", "5481788\n993054972\n", "WebAssembly 结构化栈字节码虚拟机(函数帧/分支/线性内存, ~548万步)", CORE),
    Bench("roaring_bitmap_ops", "10510971\n962727049\n", "Roaring 混合 Array/Bitmap 压缩位图集合代数与 rank 查询(600次)", CORE),
    Bench("dinic_maxflow", "469628\n547016863\n", "Dinic 阻塞流最大流求解器(BFS层次图+DFS当前弧, 64图×512点)", CORE),
    Bench("bvh_ray_mesh", "26146\n173202367\n", "3D BVH 包围盒树构建与 Möller-Trumbore 光线三角形网格求交(1536面/4万射线)", CORE),
]

BY_NAME = {b.name: b for b in BENCHES}


class _CmdResult:
    def __init__(self, stdout: str = "", stderr: str = "", returncode: int = 0):
        self.stdout = stdout
        self.stderr = stderr
        self.returncode = returncode


def run(cmd, **kw):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, **kw)
    except Exception as e:
        return _CmdResult(stdout="", stderr=str(e), returncode=1)


# Runner-level transport failures must not invalidate a whole shard. A Windows
# runner can exhaust the loopback socket buffer or the ephemeral port table
# between measurement rounds, and the implementation under test then dies with
# WSAENOBUFS/WSAEADDRINUSE before it produces a sample. Those failures are
# cleared by the capacity cooldown, so they are retried; every other failure
# is reported and fails the shard exactly as before.
TRANSIENT_RUN_MARKERS = (
    "os error 10055",  # WSAENOBUFS: socket buffer or accept queue exhausted
    "os error 10048",  # WSAEADDRINUSE: local port already assigned
    "os error 10054",  # WSAECONNRESET: connection reset by peer
    "lacked sufficient buffer space",
    "queue was full",
    "connection reset by peer",
    "connection aborted",
)
TRANSIENT_RETRY_ATTEMPTS = 2
TRANSIENT_RETRY_COOLDOWN_S = 10.0


def run_failure_diagnostic(message: str) -> str:
    """Return the measured program's own diagnostic from a run failure.

    A failed run reports ``run failed <path>: <diagnostic>``. The path may
    contain a drive colon, so the diagnostic is taken from the end of the
    message, and an empty diagnostic means the program died without saying
    anything.
    """
    text = message.rstrip("\n")
    if not text.startswith("run failed ") and not text.startswith("curve run failed "):
        return text
    if text.endswith(": "):
        return ""
    separator, _, tail = text.rpartition(": ")
    return tail if separator else text


def is_transient_run_failure(message: str, *, loopback_workload: bool = False) -> bool:
    """True for transport failures that a later attempt can clear."""
    lowered = message.lower()
    if any(marker in lowered for marker in TRANSIENT_RUN_MARKERS):
        return True
    # A socket-heavy workload can also die without any diagnostic when the
    # Windows transport stack gives up under TIME_WAIT pressure, so the run
    # leaves no message to classify. Only socket workloads get that leniency;
    # a silent death anywhere else stays a hard failure.
    if loopback_workload and not run_failure_diagnostic(message).strip():
        return True
    return False


def timed_runs(
    path: str,
    n: int,
    discard_first: bool = False,
    sample_interval_s: float | None = None,
    timeout_s: float | None = None,
    cwd: Path | None = None,
    before_run=None,
    adaptive_max_iters: int = 0,
) -> RunStats:
    """Wall best/median + median peak RSS + median CPU.

    Timing runs never sample (keeps wall clean). If sample_interval_s is set,
    one extra run captures the RSS curve. When adaptive_max_iters > n and the
    initial n samples show high variance (median/best > 1.15) or short wall time
    (median < 5 ms), sampling continues up to adaptive_max_iters total runs.
    """
    walls: list[float] = []
    rss: list[float] = []
    cpus: list[float] = []
    out = ""

    def _run_sample() -> tuple[float, float, float, str]:
        if before_run is not None:
            before_run()
        s = run_one(
            [path], sample_interval_s=None, timeout_s=timeout_s, cwd=cwd, verify_rss_output=True
        )
        if timeout_s is not None and s.wall_s >= timeout_s and s.returncode != 0:
            raise SystemExit(f"TIMEOUT {path}: {s.wall_s:.1f}s >= {timeout_s:.1f}s")
        if s.returncode != 0:
            err = s.stderr.decode("utf-8", "replace")[-400:]
            raise SystemExit(f"run failed {path}: {err}")
        return s.wall_s, s.max_rss_mib, s.cpu_s, s.stdout.decode("utf-8", "replace")

    total = n + (1 if discard_first else 0)
    for i in range(total):
        w, r, c, text = _run_sample()
        if discard_first and i == 0:
            continue
        walls.append(w)
        rss.append(r)
        cpus.append(c)
        out = text

    if adaptive_max_iters > len(walls) and walls:
        best_w = min(walls)
        med_w = median(walls)
        if med_w < 0.005 or (best_w > 0 and (med_w / best_w) > 1.15):
            while len(walls) < adaptive_max_iters:
                w, r, c, text = _run_sample()
                walls.append(w)
                rss.append(r)
                cpus.append(c)
                out = text

    curve: tuple[tuple[float, float], ...] = ()
    if sample_interval_s is not None and sample_interval_s > 0:
        if before_run is not None:
            before_run()
        cs = run_one(
            [path],
            sample_interval_s=sample_interval_s,
            verify_rss_output=True,
            timeout_s=timeout_s,
            cwd=cwd,
        )
        if cs.returncode != 0:
            err = cs.stderr.decode("utf-8", "replace")[-400:]
            raise SystemExit(f"curve run failed {path}: {err}")
        curve = cs.rss_curve
        # prefer curve-run stdout only if timing had none (shouldn't happen)
        if not out:
            out = cs.stdout.decode("utf-8", "replace")
    return RunStats(
        best_s=min(walls),
        med_s=median(walls),
        med_rss_mib=median(rss),
        max_rss_mib=max(rss),
        med_cpu_s=median(cpus),
        stdout=out,
        rss_curve=curve,
        iters=len(walls),
    )


def _curve_slug(name: str) -> str:
    return (
        name.replace(" ", "_")
        .replace("-", "")
        .replace("/", "_")
        .replace(".", "p")
    )


def best_compile(cmd: list[str], n: int, *, env: dict[str, str] | None = None) -> float:
    times: list[float] = []
    for _ in range(n):
        t0 = time.perf_counter()
        p = run(cmd, env=env)
        dt = time.perf_counter() - t0
        if p.returncode != 0:
            detail = "\n".join(x for x in (p.stdout.strip(), p.stderr.strip()) if x)
            raise SystemExit(
                f"compile failed {cmd}:\n{detail[-1200:]}"
            )
        times.append(dt)
    return min(times)


def which(name: str) -> str | None:
    return shutil.which(name)


def ver_line(cmd: list[str]) -> str:
    p = run(cmd)
    s = (p.stdout or p.stderr).strip().splitlines()
    return s[0] if s else "?"


def xu_src(name: str) -> Path:
    return BENCH_ROOT / "tests" / "bench" / f"{name}.xu"


def cross_src(name: str, ext: str) -> Path:
    return CROSS / f"{name}.{ext}"


def peer_sources(name: str, ext: str) -> list[str]:
    sources = [str(cross_src(name, ext))]
    # C includes the header and Rust resolves `mod aes_software`; Go needs
    # the shared software kernel passed as another source file.
    if name.startswith(("aes128_", "aes192_", "aes256_")) and ext == "go":
        sources.append(str(CROSS / f"aes_software.{ext}"))
    return sources


def parse_benches(s: str | None) -> list[Bench]:
    if not s:
        return list(BENCHES)
    out = []
    for part in s.split(","):
        name = part.strip()
        if not name:
            continue
        if name not in BY_NAME:
            raise SystemExit(
                f"unknown bench {name!r}; known: {', '.join(BY_NAME)}"
            )
        out.append(BY_NAME[name])
    if not out:
        raise SystemExit("empty --benches")
    return out


# Fixed per-benchmark compile and harness overhead so tiny workloads don't pile
# into one shard with disproportionate build/launch time.
SHARD_BASE_WEIGHT = 4
SHARD_WEIGHTS: dict[str, int] = {
    "aes256_decrypt": 26,
    "aes256_encrypt": 24,
    "aes192_decrypt": 22,
    "osprey_binarytrees": 19,
    "aes192_encrypt": 18,
    "aes128_decrypt": 18,
    "aes128_encrypt": 17,
    "strings_io": 11,
    "algorithm_search": 9,
    "math_bits": 6,
    "http_concurrent": 6,
    "loop_sum": 5,
    "match_sum": 4,
    "md5_chain": 4,
    "aes256_key_setup": 4,
    "aes192_key_setup": 4,
    "aes128_key_setup": 4,
    "gcd_sum": 3,
    "plb2_nqueen": 3,
    "plb2_bedcov": 3,
    "scimark_lu": 3,
    "treap_ops": 3,
    "osprey_coprime": 2,
    "scan_dep": 2,
    "copy_bytes": 2,
    "chase_index": 2,
    "file_roundtrip": 2,
    "plb2_sudoku": 2,
    "scimark_fft": 2,
    "scimark_sor": 2,
    "scimark_sparse": 2,
    "scimark_montecarlo": 2,
    "awfy_richards": 2,
    "awfy_json_parser": 2,
    "csv_aggregate": 2,
    "astar_maze": 2,
    "levenshtein_dp": 2,
    "http_router_parse": 2,
    "websocket_frame": 2,
    "protobuf_varint": 2,
    "toml_config_parse": 2,
    "template_render": 2,
    "hmac_pbkdf2": 2,
    "btree_index": 2,
    "lsm_compaction": 2,
    "bm25_search": 2,
    "sql_query_exec": 2,
    "consistent_hash": 2,
    "wal_log_recovery": 2,
    "expr_bytecode_vm": 2,
    "myers_diff": 2,
    "slab_allocator": 2,
    "timing_wheel": 2,
    "lz4_block_codec": 2,
    "utf8_text_norm": 2,
    "raytrace_sphere": 2,
    "image_sobel_blur": 2,
    "physics_collision": 2,
    "mlp_inference": 2,
    "kmeans_cluster": 2,
    "order_book_match": 2,
    "x25519_dh": 2,
    "parallel_mapreduce": 2,
    "regexp_log_ops": 2,
    "regexp_search_cap": 2,
    "bpe_tokenizer": 2,
    "llama_quant_infer": 2,
    "hnsw_ann_search": 2,
    "qoi_image_codec": 2,
    "jpeg_dct_rle": 2,
    "audio_biquad_dsp": 2,
    "deflate_codec": 2,
    "gapbs_pagerank": 2,
    "gapbs_sssp_dijkstra": 2,
    "gapbs_triangle_count": 2,
    "riscv32_emulator": 2,
    "awfy_deltablue": 2,
    "awfy_havlak": 2,
    "cdcl_sat_solver": 2,
    "smith_waterman": 2,
    "bwt_fm_index": 2,
    "rtree_geospatial": 2,
    "ip_radix_lpm": 2,
    "reed_solomon_gf256": 2,
    "flexbox_layout": 2,
    "markdown_render": 2,
    "chess_alphabeta": 2,
    "des_network_sim": 2,
    "lbm_fluid_2d": 2,
    "blackscholes_opt": 2,
    "mlkem_ntt": 2,
    "related_post_gen": 2,
    "raft_sim": 2,
    "onebrc_parallel": 2,
    "resp_kv_concurrent": 2,
    "polybench_cholesky": 2,
    "polybench_fdtd_2d": 2,
    "blake3_merkle": 2,
    "rans_entropy_codec": 2,
    "wasm_stack_vm": 2,
    "roaring_bitmap_ops": 2,
    "dinic_maxflow": 2,
    "bvh_ray_mesh": 2,
}


def bench_shard_weight(bench: Bench) -> int:
    """Return estimated relative CI cost for balanced shard packing."""
    extra = SHARD_WEIGHTS.get(bench.name, 1 if bench.xu_opt_matrix else 0)
    return SHARD_BASE_WEIGHT + extra


def parse_shard(spec: str) -> tuple[int, int]:
    """Parse a 1-based 'k/N' shard specifier and validate bounds."""
    match = re.fullmatch(r"\s*(\d+)\s*/\s*(\d+)\s*", spec)
    if not match:
        raise ValueError(f"invalid shard spec {spec!r}; expected k/N")
    index, total = int(match.group(1)), int(match.group(2))
    if total < 1 or index < 1 or index > total:
        raise ValueError(f"shard spec {spec!r} out of range (need 1 <= k <= N and N >= 1)")
    return index, total


HEAVY_CPU_SPACER_BENCHES = frozenset({
    "scimark_fft",
    "scimark_lu",
    "scimark_sor",
    "scimark_sparse",
    "scimark_montecarlo",
    "cdcl_sat_solver",
    "llama_quant_infer",
    "mlkem_ntt",
    "lbm_fluid_2d",
    "smith_waterman",
    "bwt_fm_index",
    "chess_alphabeta",
})


def interleave_loopback_benches(benches: list[Bench]) -> list[Bench]:
    """Space loopback TCP workloads across heavy pure-CPU workloads to mask Windows TIME_WAIT recycling."""
    loopbacks = [b for b in benches if b.loopback_connections > 0]
    if not loopbacks or len(benches) <= 2:
        return list(benches)
    others = [b for b in benches if b.loopback_connections == 0]
    if not others:
        return list(benches)
    heavy = [b for b in others if b.name in HEAVY_CPU_SPACER_BENCHES]
    regular = [b for b in others if b.name not in HEAVY_CPU_SPACER_BENCHES]
    cpu_pool = heavy + regular
    stride = max(1, len(cpu_pool) // len(loopbacks))
    ordered: list[Bench] = []
    cpu_idx = 0
    for lb in loopbacks:
        ordered.append(lb)
        end_idx = min(len(cpu_pool), cpu_idx + stride)
        ordered.extend(cpu_pool[cpu_idx:end_idx])
        cpu_idx = end_idx
    ordered.extend(cpu_pool[cpu_idx:])
    return ordered


def binary_text_bytes(path: Path) -> int:
    """Extract native .text / __TEXT,__text section size in bytes across Mach-O, ELF, and PE."""
    import struct as _struct

    try:
        data = path.read_bytes()
    except OSError:
        return 0
    if len(data) < 64:
        return 0
    magic_le = _struct.unpack_from("<I", data, 0)[0]
    if magic_le == 0xFEEDFACF:
        ncmds = _struct.unpack_from("<I", data, 16)[0]
        off = 32
        text_total = 0
        for _ in range(ncmds):
            if off + 8 > len(data):
                break
            cmd, cmdsize = _struct.unpack_from("<II", data, off)
            if cmdsize < 8 or off + cmdsize > len(data):
                break
            if cmd == 0x19 and cmdsize >= 72:
                nsects = _struct.unpack_from("<I", data, off + 64)[0]
                soff = off + 72
                for _s in range(nsects):
                    if soff + 80 > off + cmdsize:
                        break
                    sectname = data[soff : soff + 16].split(b"\x00", 1)[0]
                    segname = data[soff + 16 : soff + 32].split(b"\x00", 1)[0]
                    sz = _struct.unpack_from("<Q", data, soff + 40)[0]
                    if segname == b"__TEXT" and sectname == b"__text":
                        text_total += int(sz)
                    soff += 80
            off += cmdsize
        return text_total
    if data[:4] == b"\x7fELF":
        ei_class = data[4]
        if ei_class == 2 and len(data) >= 64:
            e_shoff = _struct.unpack_from("<Q", data, 40)[0]
            e_shentsize, e_shnum, e_shstrndx = _struct.unpack_from("<HHH", data, 58)
            if e_shoff and e_shstrndx < e_shnum:
                str_hdr = e_shoff + e_shstrndx * e_shentsize
                if str_hdr + 64 <= len(data):
                    str_off, str_sz = _struct.unpack_from("<QQ", data, str_hdr + 24)
                    shstr = data[str_off : str_off + str_sz]
                    total = 0
                    for i in range(e_shnum):
                        sh = e_shoff + i * e_shentsize
                        if sh + 64 > len(data):
                            break
                        nm_off = _struct.unpack_from("<I", data, sh)[0]
                        sh_size = _struct.unpack_from("<Q", data, sh + 32)[0]
                        nm = shstr[nm_off:].split(b"\x00", 1)[0] if nm_off < len(shstr) else b""
                        if nm == b".text":
                            total += int(sh_size)
                    return total
    if data[:2] == b"MZ":
        pe_off = _struct.unpack_from("<I", data, 0x3C)[0]
        if pe_off + 24 <= len(data) and data[pe_off : pe_off + 4] == b"PE\x00\x00":
            nsects = _struct.unpack_from("<H", data, pe_off + 6)[0]
            opt_sz = _struct.unpack_from("<H", data, pe_off + 20)[0]
            soff = pe_off + 24 + opt_sz
            total = 0
            for _ in range(nsects):
                if soff + 40 > len(data):
                    break
                nm = data[soff : soff + 8].split(b"\x00", 1)[0]
                vsz, _va, rawsz = _struct.unpack_from("<III", data, soff + 8)
                if nm == b".text":
                    total += int(vsz or rawsz)
                soff += 40
            return total
    return 0


def partition_shards(benches: list[Bench], total: int) -> list[list[Bench]]:
    """Deterministically partition benches into `total` cost-balanced shards via LPT."""
    if total < 1:
        raise ValueError(f"shard total must be >= 1, got {total}")
    if total == 1:
        return [list(benches)]
    pos = {b.name: i for i, b in enumerate(benches)}
    ordered = sorted(benches, key=lambda b: (-bench_shard_weight(b), pos[b.name]))
    loads = [0] * total
    buckets: list[list[Bench]] = [[] for _ in range(total)]
    for bench in ordered:
        idx = min(range(total), key=lambda i: (loads[i], len(buckets[i]), i))
        buckets[idx].append(bench)
        loads[idx] += bench_shard_weight(bench)
    for bucket in buckets:
        bucket.sort(key=lambda b: pos[b.name])
    return buckets


def select_shard(benches: list[Bench], index: int, total: int) -> list[Bench]:
    """Select 1-based shard `index` out of `total` partitions."""
    if total < 1 or index < 1 or index > total:
        raise ValueError(f"shard {index}/{total} out of range")
    return partition_shards(benches, total)[index - 1]


def collect_host_metadata() -> dict[str, object]:
    """Best-effort host CPU/OS metadata for cross-run comparability."""
    cpu_model = "unknown"
    try:
        if sys.platform == "darwin":
            out = subprocess.check_output(
                ["sysctl", "-n", "machdep.cpu.brand_string"],
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=3,
            ).strip()
            if out:
                cpu_model = out
        elif sys.platform.startswith("linux"):
            cpuinfo = Path("/proc/cpuinfo")
            if cpuinfo.is_file():
                for line in cpuinfo.read_text(encoding="utf-8", errors="replace").splitlines():
                    if ":" in line:
                        key, val = line.split(":", 1)
                        if key.strip().lower() in ("model name", "hardware", "processor"):
                            v = val.strip()
                            if v and not v.isdigit():
                                cpu_model = v
                                break
            if cpu_model == "unknown":
                out = subprocess.check_output(
                    ["lscpu"],
                    stderr=subprocess.DEVNULL,
                    text=True,
                    timeout=3,
                )
                for line in out.splitlines():
                    if ":" in line:
                        key, val = line.split(":", 1)
                        if key.strip().lower() == "model name" and val.strip():
                            cpu_model = val.strip()
                            break
        elif sys.platform == "win32":
            cpu_model = (
                platform.processor().strip()
                or os.environ.get("PROCESSOR_IDENTIFIER", "").strip()
                or "unknown"
            )
        else:
            cpu_model = platform.processor().strip() or "unknown"
    except Exception:
        cpu_model = "unknown"

    logical_cpus = os.cpu_count() or 0
    machine = platform.machine().strip() or "unknown"
    os_release = platform.release().strip() or "unknown"
    return {
        "cpu_model": cpu_model,
        "logical_cpus": logical_cpus,
        "machine": machine,
        "os_release": os_release,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", help="write report here (required unless --list)")
    ap.add_argument(
        "--xu",
        default=os.environ.get("XU_COMPILER"),
        help="hosted product Xu compiler (default: canonical hosted seed resolver)",
    )
    ap.add_argument(
        "--xu-target",
        choices=("macos-arm64", "macos-x64"),
        help="benchmark a macOS target emitted by product Xu (x64 uses Rosetta)",
    )
    ap.add_argument("--cc", choices=("clang", "gcc"),
                    help="C compiler (default: clang, falling back to gcc on the host)")
    ap.add_argument("--cxx", choices=("clang++", "g++"),
                    help="C++ compiler (default: clang++, falling back to g++ on the host)")
    ap.add_argument("--skip-compile-times", action="store_true")
    ap.add_argument(
        "--benches",
        help="comma-separated subset, e.g. loop_sum,fib",
    )
    ap.add_argument(
        "--quick",
        action="store_true",
        help="skip debug-peer builds and compile-time section; keep default Xu plus C, C++ and Rust O1–O3",
    )
    ap.add_argument(
        "--full",
        action="store_true",
        help="debug language builds for every bench (O1–O3 are always included)",
    )
    ap.add_argument(
        "--iters",
        type=int,
        default=RUN_ITERS,
        help=f"timed runs per binary (default {RUN_ITERS})",
    )
    ap.add_argument(
        "--adaptive-max-iters",
        type=int,
        default=0,
        help="extend noisy (median/best > 1.15) or short (< 5ms) runs up to N samples (0 disables)",
    )
    ap.add_argument(
        "--discard-first",
        action="store_true",
        help="run once untimed before sampling (drop cold-cache first hit)",
    )
    ap.add_argument(
        "--sample-ms",
        type=float,
        default=5.0,
        help="live RSS sample interval in ms (0=disable curves; default 5)",
    )
    ap.add_argument(
        "--curves-dir",
        help="write RSS CSV+SVG curves here (default: <out>.curves/)",
    )
    ap.add_argument(
        "--shard",
        default=None,
        help="run 1-based shard k/N using cost-balanced partitioning",
    )
    ap.add_argument(
        "--max-text-kib",
        type=float,
        default=None,
        help="optional code-size gate: fail if Xu .text section exceeds this KiB ceiling",
    )
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    if args.out:
        Path(args.out).expanduser().parent.mkdir(parents=True, exist_ok=True)
    if args.iters < 1:
        raise SystemExit("--iters must be >= 1")
    if args.adaptive_max_iters < 0:
        raise SystemExit("--adaptive-max-iters must be >= 0")
    if args.sample_ms < 0:
        raise SystemExit("--sample-ms must be >= 0")

    shard_spec: tuple[int, int] | None = None
    if args.shard is not None:
        try:
            shard_spec = parse_shard(args.shard)
        except ValueError as exc:
            raise SystemExit(f"--shard: {exc}")

    selected = parse_benches(args.benches)
    if shard_spec is not None:
        shard_index, shard_total = shard_spec
        selected = select_shard(selected, shard_index, shard_total)
        if not args.benches and not args.list:
            selected = interleave_loopback_benches(selected)

    if args.list:
        if shard_spec is not None:
            total_w = sum(bench_shard_weight(b) for b in selected)
            print(f"# shard {shard_spec[0]}/{shard_spec[1]}: {len(selected)} benches, total_weight={total_w}")
        listed = selected if (args.benches or shard_spec is not None) else BENCHES
        print(f"{'bench':<16} {'langs':<22} face")
        for b in listed:
            print(f"{b.name:<16} {','.join(b.langs):<22} {b.face}")
        return

    if not args.out:
        raise SystemExit("--out is required (or use --list)")

    if shard_spec is not None and not selected:
        raise SystemExit(
            f"shard {shard_spec[0]}/{shard_spec[1]} has no workloads for the requested selection"
        )

    xu_compiler = resolve_product_xu(args.xu)
    raw_machine = platform.machine().lower()
    if raw_machine in ("arm64", "aarch64"):
        host_machine = "arm64"
    elif raw_machine in ("x86_64", "amd64"):
        host_machine = "x86_64"
    else:
        host_machine = raw_machine

    if args.xu_target == "macos-arm64" and host_machine != "arm64":
        raise SystemExit("macos-arm64 benchmark execution requires an arm64 host")
    if args.xu_target == "macos-x64" and host_machine not in ("arm64", "x86_64"):
        raise SystemExit("macos-x64 benchmark execution requires x64 or Rosetta")
    cross_arch = args.xu_target == "macos-x64" and host_machine == "arm64"
    if cross_arch:
        unsupported = [b.name for b in selected if "c" not in b.langs]
        if unsupported:
            raise SystemExit(
                "cross-architecture comparison requires a C peer; "
                f"unsupported: {', '.join(unsupported)}"
            )
    xu_target_flags = (
        ["--target", args.xu_target] if args.xu_target else []
    )
    clang_arch_flags: list[str] = []
    if sys.platform == "darwin" and Path("/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk").exists():
        clang_arch_flags.extend(["-isysroot", "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"])
    if args.xu_target == "macos-arm64":
        clang_arch_flags.extend(["-arch", "arm64"])
    elif args.xu_target == "macos-x64":
        clang_arch_flags.extend(["-arch", "x86_64"])
    want_debug_peers = args.full or not args.quick
    tmp = Path(tempfile.mkdtemp(prefix="xu_cross_"))
    lines: list[str] = []

    def log(s=""):
        print(s, flush=True)
        lines.append(s)

    def record(impl, bench, status, **values):
        log('# result: ' + json.dumps(dict(impl=impl, bench=bench, status=status, **values)))

    host = f"{platform.system()} {platform.machine()}"
    log(f"# host: {host}")
    log(f"# date: {time.strftime('%Y-%m-%d %H:%M')}")
    log(f"# lane: {LANE}")
    log(f"# xu: {xu_compiler} (hosted product)")
    log(f"# xu target: {args.xu_target or 'host default'}")
    disc = " discard-first=yes" if args.discard_first else " discard-first=no"
    sample_s = None if args.sample_ms <= 0 else args.sample_ms / 1000.0
    curves_dir: Path | None = None
    if sample_s is not None:
        if args.curves_dir:
            curves_dir = Path(args.curves_dir)
        else:
            curves_dir = Path(str(Path(args.out)) + ".curves")
    log(
        f"# run: best+median wall of {args.iters}{disc}; "
        f"median peak RSS + CPU(user+sys); compile best-of-{COMPILE_ITERS}; "
        "time ratios use median wall"
    )
    if sample_s is None:
        log("# curves: disabled (--sample-ms=0)")
    else:
        log(
            f"# curves: live RSS every {args.sample_ms:g}ms -> {curves_dir}"
        )
    log(
        "# method: plb2-style whole-program wall; same algorithm (not peak golf); "
        "AOT no warmup; startup is an intentional short-process cell; "
        "RSS collected separately on Linux; curve=live poll (libproc|/proc|ps)"
    )
    if args.adaptive_max_iters > args.iters:
        log(f"# adaptive_max_iters: {args.adaptive_max_iters}")
    log(f"# rss_method: {peak_rss_method()}")
    log(f"# host: {json.dumps(collect_host_metadata(), ensure_ascii=False, sort_keys=True)}")
    log(
        "# suite: language-capability (same algorithm; int=i64; while-counted)"
    )
    log(f"# benches: {', '.join(b.name for b in selected)}")
    if shard_spec is not None:
        log(f"# shard: {shard_spec[0]}/{shard_spec[1]}")
    if cross_arch:
        log("# cross-arch peers: clang/clang++ only (Go/Rust host binaries omitted)")
    # Cross-target Apple flags require Clang/Clang++. GCC/G++ fallback is host-only and
    # must retain its own identity in every timing/size/compile row.
    c_name = select_c_compiler(args.cc, args.xu_target)
    c_levels = c_profiles(c_name)
    cxx_name = select_cxx_compiler(args.cxx, args.xu_target)
    cxx_levels = cxx_profiles(cxx_name)
    tools = {
        "go": which("go"),
        "cc": which(c_name),
        "cxx": which(cxx_name),
        "rustc": which("rustc"),
    }
    if tools["go"]:
        log(f"# go: {ver_line(['go', 'version'])}")
    if tools["cc"]:
        log(f"# {c_name}: {ver_line([c_name, '--version'])}")
    if tools["cxx"]:
        log(f"# {cxx_name}: {ver_line([cxx_name, '--version'])}")
    if tools["rustc"]:
        log(f"# rustc: {ver_line(['rustc', '--version'])}")
    log("")

    jobs: list[tuple[str, str, list[str], Path]] = []
    ext = ".exe" if sys.platform == "win32" else ""

    def add(name, bench, cmd, out_bin):
        jobs.append((name, bench, cmd, out_bin))

    def xu_compile_argv(src: Path, flags: list[str], out: Path) -> list[str]:
        return product_compile_argv(xu_compiler, "build", str(src),
                                    *xu_target_flags, *flags, "-o", str(out),
                                    runner=PRODUCT_RUNNER)

    def add_xu(bench: Bench, flags: list[str], label: str, tag: str):
        out = tmp / f"xu_{bench.name}_{tag}{ext}"
        add(label, bench.name, xu_compile_argv(xu_src(bench.name), flags, out), out)

    for bench in selected:
        add_xu(bench, [], "Xu", "prod")
        if want_debug_peers and bench.xu_opt_matrix:
            add_xu(bench, ["--no-opt"], "xu --no-opt", "noopt")

        langs = bench.langs
        if "go" in langs and tools["go"] and not cross_arch:
            out = tmp / f"go_{bench.name}{ext}"
            add(
                "go build",
                bench.name,
                ["go", "build", "-o", str(out), *peer_sources(bench.name, "go")],
                out,
            )
        if "c" in langs and tools["cc"]:
            src = cross_src(bench.name, "c")
            if bench.name in PCRE2_BENCHES and (cross_arch or pcre2_compile_flags() is None):
                reason = "cross-arch target" if cross_arch else "libpcre2-8 unavailable"
                log(f"# note: skipping C peer for {bench.name} ({reason})")
            else:
                if args.full or (want_debug_peers and bench.xu_opt_matrix):
                    out0 = tmp / f"c_{bench.name}_o0{ext}"
                    cmd0 = c_compile_argv(c_name, src, ["-O0"], out0, clang_arch_flags=clang_arch_flags)
                    if cmd0 is not None:
                        add(f"{c_name} -O0", bench.name, cmd0, out0)
                for _level, label, flags, tag in c_levels:
                    out = tmp / f"c_{bench.name}_{tag}{ext}"
                    cmd = c_compile_argv(c_name, src, flags, out, clang_arch_flags=clang_arch_flags)
                    if cmd is not None:
                        add(label, bench.name, cmd, out)
        if "cpp" in langs and tools["cxx"]:
            src = cross_src(bench.name, "cpp")
            if bench.name in PCRE2_BENCHES and (cross_arch or pcre2_compile_flags() is None):
                reason = "cross-arch target" if cross_arch else "libpcre2-8 unavailable"
                log(f"# note: skipping C++ peer for {bench.name} ({reason})")
            else:
                if args.full or (want_debug_peers and bench.xu_opt_matrix):
                    out0 = tmp / f"cxx_{bench.name}_o0{ext}"
                    cmd0 = cxx_compile_argv(cxx_name, src, ["-O0"], out0, clang_arch_flags=clang_arch_flags)
                    if cmd0 is not None:
                        add(f"{cxx_name} -O0", bench.name, cmd0, out0)
                for _level, label, flags, tag in cxx_levels:
                    out = tmp / f"cxx_{bench.name}_{tag}{ext}"
                    cmd = cxx_compile_argv(cxx_name, src, flags, out, clang_arch_flags=clang_arch_flags)
                    if cmd is not None:
                        add(label, bench.name, cmd, out)
        if "rs" in langs and tools["rustc"] and not cross_arch:
            src = cross_src(bench.name, "rs")
            use_cargo = bench.name in CARGO_REGEX_BENCHES
            if use_cargo and not has_cargo_for():
                log(f"# note: skipping Rust peer for {bench.name} (cargo unavailable)")
            else:
                if args.full or (want_debug_peers and bench.xu_opt_matrix):
                    out0 = tmp / f"rs_{bench.name}_o0{ext}"
                    if use_cargo:
                        cmd0 = cargo_rust_compile_argv(None, src, 0, out0, target_dir=tmp / "cargo_regex")
                    else:
                        cmd0 = ["rustc", "-C", "opt-level=0", "-o", str(out0), str(src)]
                    if cmd0 is not None:
                        add("rustc -O0", bench.name, cmd0, out0)
                for level, label, flags, tag in RUST_LEVELS:
                    out = tmp / f"rs_{bench.name}_{tag}{ext}"
                    if use_cargo:
                        cmd = cargo_rust_compile_argv(None, src, level, out, target_dir=tmp / "cargo_regex")
                    else:
                        cmd = ["rustc", *flags, "-o", str(out), str(src)]
                    if cmd is not None:
                        add(label, bench.name, cmd, out)

    log("## runtime + resources + binary size")
    log(
        f"{'impl':<22} {'bench':<14} {'best_ms':>8} {'med_ms':>8} "
        f"{'rss_mib':>8} {'cpu_ms':>8} {'bytes':>10}  stdout"
    )
    # (impl, bench, best_ms, med_ms, rss_mib, cpu_ms, bytes, ok, curve)
    results: list[
        tuple[str, str, float, float, float, float, int, str, tuple]
    ] = []
    # bench -> {impl: curve}
    curves_by_bench: dict[str, dict[str, tuple]] = {}
    # Every executable runs in a private benchmark directory. This keeps file
    # I/O payloads out of the checkout and gives every language the same path.
    run_dirs: dict[str, Path] = {}
    for bench in selected:
        run_dir = tmp / "run" / bench.name
        run_dir.mkdir(parents=True, exist_ok=True)
        run_dirs[bench.name] = run_dir
    fail_mismatch = False
    xu_base_s: dict[str, float] = {}
    for name, bench, cmd, out_bin in jobs:
        p = run(cmd)
        if p.returncode != 0:
            fail_mismatch = True
            log(
                f"{name:<22} {bench:<14} {'FAIL':>8} {'':>8} "
                f"{'':>8} {'':>8} {'':>10}  compile"
            )
            detail = "\n".join(x for x in (p.stdout.strip(), p.stderr.strip()) if x)
            err = detail[-800:] or f'compiler exit status {p.returncode}'
            log(err)
            record(name, bench, 'compile_failed', error=err)
            continue
        os.chmod(out_bin, 0o755)
        sz = out_bin.stat().st_size
        tx_sz = binary_text_bytes(out_bin)
        timeout = None
        if name.startswith("xu") and name != XU_BASE and bench in xu_base_s:
            # Unoptimized references may legitimately be much slower than a
            # newly optimized product build. Allow ordinary runner jitter;
            # the timeout detects hangs, while stdout checks detect errors.
            timeout = max(xu_base_s[bench] * 5.0, 30.0)
        st = None
        for attempt in range(TRANSIENT_RETRY_ATTEMPTS + 1):
            try:
                st = timed_runs(
                    str(out_bin),
                    args.iters,
                    discard_first=args.discard_first,
                    sample_interval_s=sample_s,
                    timeout_s=timeout,
                    cwd=run_dirs[bench],
                    before_run=(lambda: wait_for_loopback_capacity(BY_NAME[bench].loopback_connections)) if BY_NAME[bench].loopback_connections else None,
                    adaptive_max_iters=args.adaptive_max_iters,
                )
                break
            except (SystemExit, RuntimeError) as e:
                if attempt < TRANSIENT_RETRY_ATTEMPTS and is_transient_run_failure(
                    str(e), loopback_workload=bool(BY_NAME[bench].loopback_connections)
                ):
                    log(
                        f"{name:<22} {bench:<14} transient failure, retrying "
                        f"({attempt + 1}/{TRANSIENT_RETRY_ATTEMPTS}): {e}"
                    )
                    time.sleep(TRANSIENT_RETRY_COOLDOWN_S)
                    continue
                log(
                    f"{name:<22} {bench:<14} {'FAIL':>8} {'':>8} "
                    f"{'':>8} {'':>8} {sz:10d}  {e}"
                )
                fail_mismatch = True
                record(name, bench, 'measurement_failed' if isinstance(e, RuntimeError) else 'run_failed', error=str(e))
                break
        if st is None:
            continue
        if name == XU_BASE:
            xu_base_s[bench] = st.med_s
        exp = BY_NAME[bench].expect
        actual_stdout = st.stdout.replace("\r\n", "\n")
        expected_stdout = exp.replace("\r\n", "\n")
        ok = "OK" if actual_stdout == expected_stdout else f"MISMATCH {st.stdout!r}"
        if ok != "OK":
            fail_mismatch = True
        best_ms = st.best_s * 1000
        med_ms = st.med_s * 1000
        cpu_ms = st.med_cpu_s * 1000
        if ok == 'OK':
            extra_fields = {"iters": st.iters} if (args.adaptive_max_iters > 0 or st.iters != args.iters) else {}
            record(name, bench, 'ok', wall_ms=med_ms, best_ms=best_ms,
                   rss_mib=st.med_rss_mib, cpu_ms=cpu_ms, bytes=sz, text_bytes=tx_sz, **extra_fields)
            if args.max_text_kib is not None and name == XU_BASE and (tx_sz / 1024.0) > args.max_text_kib:
                fail_mismatch = True
                log(f"# FAIL: {bench} Xu .text {tx_sz / 1024.0:.1f} KiB > --max-text-kib {args.max_text_kib:.1f}")
        else:
            record(name, bench, 'stdout_mismatch', error=ok)
        spark = sparkline(st.rss_curve) if st.rss_curve else ""
        iters_note = f"  [n={st.iters}]" if st.iters and st.iters != args.iters else ""
        extra = (f"  {spark}" if spark else "") + iters_note
        log(
            f"{name:<22} {bench:<14} {best_ms:8.1f} {med_ms:8.1f} "
            f"{st.med_rss_mib:8.2f} {cpu_ms:8.1f} {sz:10d}  {ok}{extra}"
        )
        results.append(
            (
                name,
                bench,
                best_ms,
                med_ms,
                st.med_rss_mib,
                cpu_ms,
                sz,
                ok,
                st.rss_curve,
            )
        )
        if st.rss_curve:
            curves_by_bench.setdefault(bench, {})[name] = st.rss_curve
            if curves_dir is not None:
                csv_path = curves_dir / f"{bench}__{_curve_slug(name)}.csv"
                write_curve_csv(csv_path, st.rss_curve)

    skip_ct = args.skip_compile_times or args.quick
    if not skip_ct:
        log("")
        log("## compile (already-built compilers, best-of-5)")
        log(f"{'impl':<22} {'bench':<14} {'best_ms':>8}")
        compile_jobs: list[tuple[str, str, list[str], dict[str, str] | None]] = []
        xu_ct_cache = tmp / "xu_ct_cache"
        xu_ct_home = tmp / "xu_ct_home"
        xu_ct_env = product_compile_env(xu_ct_cache, xu_ct_home, root=ROOT)
        for bench in selected:
            for _level, label, flags, tag in XU_LEVELS:
                compile_jobs.append(
                    (
                        label,
                        bench.name,
                        [
                            str(xu_compiler),
                            "build",
                            str(xu_src(bench.name)),
                            *xu_target_flags,
                            *flags,
                            "-o",
                            str(tmp / f"ct_xu_{bench.name}_{tag}{ext}"),
                        ],
                        xu_ct_env,
                    )
                )
            if "go" in bench.langs and tools["go"] and not cross_arch:
                compile_jobs.append(
                    (
                        "go build",
                        bench.name,
                        [
                            "go",
                            "build",
                            "-o",
                            str(tmp / f"ct_go_{bench.name}"),
                            *peer_sources(bench.name, "go"),
                        ],
                        None,
                    )
                )
            if "c" in bench.langs and tools["cc"] and not (
                bench.name in PCRE2_BENCHES and (cross_arch or pcre2_compile_flags() is None)
            ):
                src_c = cross_src(bench.name, "c")
                for _level, label, flags, tag in c_levels:
                    cmd_c = c_compile_argv(
                        c_name, src_c, flags, tmp / f"ct_c_{bench.name}_{tag}", clang_arch_flags=clang_arch_flags
                    )
                    if cmd_c is not None:
                        compile_jobs.append((label, bench.name, cmd_c, None))
            if "cpp" in bench.langs and tools["cxx"] and not (
                bench.name in PCRE2_BENCHES and (cross_arch or pcre2_compile_flags() is None)
            ):
                src_cxx = cross_src(bench.name, "cpp")
                for _level, label, flags, tag in cxx_levels:
                    cmd_cxx = cxx_compile_argv(
                        cxx_name, src_cxx, flags, tmp / f"ct_cxx_{bench.name}_{tag}{ext}", clang_arch_flags=clang_arch_flags
                    )
                    if cmd_cxx is not None:
                        compile_jobs.append((label, bench.name, cmd_cxx, None))
            if "rs" in bench.langs and tools["rustc"] and not cross_arch:
                src_rs = cross_src(bench.name, "rs")
                use_cargo = bench.name in CARGO_REGEX_BENCHES
                if not use_cargo or has_cargo_for():
                    for level, label, flags, tag in RUST_LEVELS:
                        ct_out = tmp / f"ct_rs_{bench.name}_{tag}"
                        if use_cargo:
                            cmd_rs = cargo_rust_compile_argv(
                                None, src_rs, level, ct_out, target_dir=tmp / "cargo_regex_ct"
                            )
                        else:
                            cmd_rs = ["rustc", *flags, "-o", str(ct_out), str(src_rs)]
                        if cmd_rs is not None:
                            compile_jobs.append((label, bench.name, cmd_rs, None))
        for name, bench, cmd, job_env in compile_jobs:
            try:
                ms = best_compile(cmd, COMPILE_ITERS, env=job_env) * 1000
                log(f"{name:<22} {bench:<14} {ms:8.1f}")
            except SystemExit as exc:
                fail_mismatch = True
                log(f"{name:<22} {bench:<14} {'FAIL':>8}  {exc}")

    SIZE_PEERS = (
        "Xu",
        "go build",
        *(label for _level, label, _flags, _tag in c_levels),
        *(label for _level, label, _flags, _tag in cxx_levels),
        "rustc -O1",
        "rustc -O2",
        "rustc -O3",
    )

    def size_rows(bench_name: str) -> list[tuple[str, int]]:
        return [
            (n, sz)
            for n, b, _best, _med, _rss, _cpu, sz, ok, _c in results
            if b == bench_name and ok == "OK"
        ]

    log("")
    log("## binary size (on-disk, not stripped)")
    log(
        f"{'impl':<22} {'bench':<14} {'bytes':>10} {'KiB':>8} {'vs Xu':>8}"
    )
    for bench in selected:
        rows = size_rows(bench.name)
        xu_sz = next((sz for n, sz in rows if n == XU_BASE), None)
        for n, sz in rows:
            kib = sz / 1024.0
            if xu_sz and sz > 0:
                rel = f"{xu_sz / sz:8.2f}×"
            else:
                rel = f"{'':>8}"
            log(f"{n:<22} {bench.name:<14} {sz:10d} {kib:8.1f} {rel}")

    log("")
    log(
        "## binary size summary  "
        "(default Xu, C, C++ and Rust O1–O3, Go, KiB, not stripped)"
    )
    col_widths = [max(12, len(p) + 2) for p in SIZE_PEERS]
    hdr = f"{'bench':<20}" + "".join(f"{p:>{w}}" for p, w in zip(SIZE_PEERS, col_widths))
    log(hdr)
    for bench in selected:
        rows = {n: sz for n, sz in size_rows(bench.name)}
        cells = []
        for p, w in zip(SIZE_PEERS, col_widths):
            if p in rows:
                cells.append(f"{rows[p] / 1024.0:{w}.1f}")
            else:
                cells.append(f"{'—':>{w}}")
        log(f"{bench.name:<20}" + "".join(cells))

    log("")
    log(
        "## .text code size summary  "
        "(native executable code section, KiB)"
    )
    log(hdr)
    job_bins = {(jn, jb): job_out for jn, jb, _jcmd, job_out in jobs}
    for bench in selected:
        ok_peers = {n for n, _sz in size_rows(bench.name)}
        tcells = []
        for p, w in zip(SIZE_PEERS, col_widths):
            jb_out = job_bins.get((p, bench.name))
            tsz = binary_text_bytes(jb_out) if (p in ok_peers and jb_out is not None) else 0
            if tsz > 0:
                tcells.append(f"{tsz / 1024.0:{w}.1f}")
            else:
                tcells.append(f"{'—':>{w}}")
        log(f"{bench.name:<20}" + "".join(tcells))

    log("")
    log(f"## vs {XU_BASE} by bench  (time/RSS/CPU/size ratios on median)")
    for bench in selected:
        xu_row = next(
            (
                (best, med, rss, cpu, sz)
                for n, b, best, med, rss, cpu, sz, ok, _c in results
                if n == XU_BASE and b == bench.name and ok == "OK"
            ),
            None,
        )
        if xu_row is None:
            continue
        xu_best, xu_med, xu_rss, xu_cpu, xu_sz = xu_row
        log("")
        log(f"### {bench.name}  ({bench.face})")
        for n, b, best_ms, med_ms, rss_mib, cpu_ms, sz, ok, _c in results:
            if b != bench.name or ok != "OK":
                continue
            def fmt_ratio(val_xu, val_peer, label):
                if val_xu > 0 and val_peer > 0:
                    return f"{label} {val_xu / val_peer:.2f}×"
                return f"{label}     — "

            t_str = fmt_ratio(xu_med, med_ms, "wall")
            r_str = fmt_ratio(xu_rss, rss_mib, "rss")
            c_str = fmt_ratio(xu_cpu, cpu_ms, "cpu")
            s_str = fmt_ratio(xu_sz, sz, "size")
            log(
                f"{n:<22} wall med {med_ms:8.1f} best {best_ms:8.1f} ms  "
                f"rss {rss_mib:6.2f} MiB  cpu {cpu_ms:8.1f} ms  "
                f"size {sz:8d}  |  "
                f"Xu {t_str}  {r_str}  {c_str}  {s_str}"
            )

    if curves_dir is not None and curves_by_bench:
        log("")
        log("## RSS curves")
        curves_dir.mkdir(parents=True, exist_ok=True)
        for bench_name, series in curves_by_bench.items():
            svg = curves_dir / f"{bench_name}.svg"
            write_rss_svg(svg, series, title=f"{bench_name} RSS over time")
            log(f"  {svg}  ({len(series)} series)")
            for impl, curve in series.items():
                log(
                    f"    {impl:<22} n={len(curve):4d}  "
                    f"peak={max(r for _t, r in curve):.2f} MiB  "
                    f"{sparkline(curve)}"
                )
        log(f"# curves dir: {curves_dir}")

    text = "\n".join(lines) + "\n"
    Path(args.out).write_text(text, encoding="utf-8")
    log(f"\n# wrote {args.out}")
    log(f"# bins in {tmp}")
    if fail_mismatch:
        log("# FAIL: compile error, stdout MISMATCH, or timeout")
        raise SystemExit(1)


if __name__ == "__main__":
    main()
