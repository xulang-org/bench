"""Transport-level run failures may be retried; every other failure still fails."""
import importlib
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import bench_crosslang as suite  # noqa: E402

WINDOWS_SOCKET_FAILURE = (
    "run failed C:\\Users\\RUNNER~1\\AppData\\Local\\Temp\\xu_cross\\rs_http_concurrent_o3.exe: "
    "dial: An operation on a socket could not be performed because the system lacked sufficient "
    "buffer space or because a queue was full. (os error 10055)"
)


def test_windows_socket_exhaustion_is_transient():
    assert suite.is_transient_run_failure(WINDOWS_SOCKET_FAILURE)
    assert suite.is_transient_run_failure("run failed x: os error 10048")
    assert suite.is_transient_run_failure("run failed x: os error 10054")
    assert suite.is_transient_run_failure("connection reset by peer")


def test_deterministic_failures_are_not_transient():
    assert not suite.is_transient_run_failure("run failed x: stdout mismatch")
    assert not suite.is_transient_run_failure("TIMEOUT x: 120.0s >= 30.0s")
    assert not suite.is_transient_run_failure("compiler exit status 1")
    assert not suite.is_transient_run_failure("")


def test_silent_failure_is_transient_only_for_socket_workloads():
    silent = "run failed C:\\Users\\RUNNER~1\\AppData\\Local\\Temp\\xu_cross\\xu_http_concurrent_prod.exe: "
    assert suite.run_failure_diagnostic(silent) == ""
    assert suite.is_transient_run_failure(silent, loopback_workload=True)
    assert not suite.is_transient_run_failure(silent, loopback_workload=False)
    assert not suite.is_transient_run_failure(silent)


def test_diagnostic_is_extracted_from_the_failure_message():
    message = (
        "run failed C:\\Users\\RUNNER~1\\AppData\\Local\\Temp\\xu_cross\\rs_http_concurrent_o3.exe: "
        "dial: An operation on a socket could not be performed (os error 10055)"
    )
    assert suite.run_failure_diagnostic(message).endswith("(os error 10055)")


def test_retry_budget_is_bounded():
    assert suite.TRANSIENT_RETRY_ATTEMPTS >= 1
    assert suite.TRANSIENT_RETRY_COOLDOWN_S > 0
