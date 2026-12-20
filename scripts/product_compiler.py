"""Shared hosted compiler selection for benchmark entry points."""
from pathlib import Path
import os
import shutil
import subprocess
import sys

BENCH_ROOT = Path(__file__).resolve().parents[1]
xu_env = os.environ.get("XU_ROOT")
if xu_env and (Path(xu_env) / "scripts/xu_host_seed.sh").is_file():
    ROOT = Path(xu_env).expanduser().resolve()
else:
    ROOT = (BENCH_ROOT.parent / "xu").resolve()
PRODUCT_RUNNER = ROOT / "scripts/run_product_compiler.sh"


def git_bash() -> Path:
    git = shutil.which("git")
    roots = list(Path(git).resolve().parents) if git else []
    roots.extend(Path(os.environ[key]) / "Git" for key in
                 ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)") if os.environ.get(key))
    for root in roots:
        bash = root / "bin/bash.exe"
        if bash.is_file():
            return bash
    raise SystemExit("Git for Windows Bash is required for the hosted seed resolver")


def product_compile_argv(compiler: Path, *arguments: str,
                         runner: Path = PRODUCT_RUNNER) -> list[str]:
    """Keep the hermetic product wrapper on native Windows as well as Unix.

    Pass paths and arguments directly, without shell interpolation. Native
    Python cannot execute a shebang script through CreateProcess on Windows.
    """
    command = [runner.as_posix(), str(compiler), *map(str, arguments)]
    if sys.platform == "win32":
        command.insert(0, str(git_bash()))
    return command


def product_compile_env(
    cache_dir: Path,
    home_dir: Path,
    *,
    root: Path = ROOT,
    base_env: dict[str, str] | None = None,
) -> dict[str, str]:
    """Build a hermetic environment matching run_product_compiler.sh without shell wrapper overhead."""
    cache_dir.mkdir(parents=True, exist_ok=True)
    home_dir.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ if base_env is None else base_env)
    env["LC_ALL"] = "C"
    env["XUPATH"] = ""
    env["XU_STDLIB_ROOT"] = (root / "src").resolve().as_posix()
    env["XU_CACHE"] = cache_dir.resolve().as_posix()
    home_posix = home_dir.resolve().as_posix()
    env["HOME"] = home_posix
    env["USERPROFILE"] = home_posix
    for key in ("XUOS", "XUARCH", "XU_BOOT_EXTRA", "XU_HEAP_STATS", "XU_SEED", "XU_PRODUCT_XUPATH"):
        env.pop(key, None)
    return env


def resolve_product_compiler(explicit: str | Path | None = None) -> Path:
    env = os.environ.copy()
    if explicit is not None:
        env["XU_SEED"] = Path(explicit).expanduser().resolve().as_posix()
    if not (ROOT / "scripts/xu_host_seed.sh").is_file():
        raise SystemExit(f"hosted seed resolver missing under XU_ROOT={ROOT}")
    command = [str(ROOT / "scripts/xu_host_seed.sh")]
    if sys.platform == "win32":
        # Native Python cannot execute .sh files or consume MSYS /d/... paths.
        # Run the same resolver in Git Bash and return a Windows-native path.
        # A bare bash may resolve to the WSL launcher on Windows runners.
        command = [str(git_bash()), "-c",
                   'PATH="/usr/bin:/bin:$PATH"; seed=$("$1/scripts/xu_host_seed.sh") || exit; cygpath -w "$seed"',
                   "xu-bench-seed", ROOT.as_posix()]
    proc = subprocess.run(command, cwd=ROOT,
                          env=env, capture_output=True, text=True, check=False)
    lines = proc.stdout.splitlines()
    if proc.returncode or len(lines) != 1:
        raise SystemExit(proc.stderr.strip() or "hosted product compiler unavailable")
    compiler = Path(lines[0])
    if not compiler.is_file() or not os.access(compiler, os.X_OK):
        raise SystemExit(f"compiler is not executable: {compiler}")
    return compiler
