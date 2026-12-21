# References & Acknowledgments

> **Maintenance Rule**: This file is audited and updated before every release (and whenever new algorithms, papers, protocols, or technical standards are introduced).

The **Xu Benchmarks & Cross-Language Suite** (`github.com/xulang-org/bench`) applies standard statistical methodology and canonical benchmark workloads. Third-party benchmark outputs retain their upstream licenses (see [`tests/bench/game/golden/README.md`](tests/bench/game/golden/README.md)).

## Statistical Methodology

- **Geometric Mean for Normalized Benchmarks**: Philip J. Fleming & John J. Wallace (CACM, 1986), [*How Not to Lie with Statistics: The Correct Way to Summarize Benchmark Results*](https://doi.org/10.1145/5666.5673) — headline core geometric mean aggregation in benchmark reporting scripts.

## Benchmark Suites & Cryptographic Workloads

- **Computer Language Benchmarks Game**: Isaac Gouy et al., [*The Computer Language Benchmarks Game*](https://benchmarksgame-team.pages.debian.net/benchmarksgame/) — `tests/bench/game/`.
- **Cryptographic Standards Used in Workloads**: NIST [*FIPS 197 (AES)*](https://doi.org/10.6028/NIST.FIPS.197), [*FIPS 180-4 (SHA-256)*](https://doi.org/10.6028/NIST.FIPS.180-4), and IETF [*RFC 8439 (ChaCha20-Poly1305)*](https://www.rfc-editor.org/rfc/rfc8439).
