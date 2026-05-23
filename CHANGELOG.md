# Changelog

All notable changes to thredr are recorded here. Versioning is
`1.NNNN`, advancing by `+0.0001` per release. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0003] — first official release

The first version released for use. Everything below was developed
during the pre-release iterations leading up to this tag.

### Core
- Six-stage build pipeline: assay → compile → link → surface →
  verify → receipt.
- Three artifact types: super-object (`.super.o` via `ld -r`),
  static archive (`lib*.a`, deterministic `ar -D`), shared library
  (`lib*.so` triplet with proper SONAME).
- Three profiles: `default`, `debug`, `freestanding`.

### Surface contracts
- `thredr surface scan|show|diff|lock|verify`.
- Semantic exit codes: `0` = no change, `1` = additive,
  `2` = breaking.

### Link-layer operations
- `thredr link compose|wrap|restrict|split` on already-built artifacts.
  - `compose` fuses N artifacts into one, chaining their receipts.
  - `wrap` brings a foreign artifact under the receipt/surface model.
  - `restrict` applies a `.surface` file as a post-build trim.
  - `split` partitions one artifact into N along a surface manifest.

### Distribution
- `thredr release` — bundles artifact + surface + lock + receipt +
  SLSA + signature into `release/<name>-<version>/` with a
  `MANIFEST.txt`. `--archive` emits a deterministic `.tar.gz`.
- `thredr diff` — artifact-level comparison: kind, size, sha256,
  SONAME, archive members, symbol surface. Exit codes match
  `surface diff` (0/1/2 = same/additive/breaking); `--strict`
  promotes additive → breaking for CI gating.

### Provenance
- Per-build human-readable receipt + SLSA v1.0 in-toto attestation.
- `thredr receipt sign` via sigstore cosign (keyless or keyed).
- `thredr receipt verify-sig` for signature verification.

### Determinism
- `SOURCE_DATE_EPOCH` honored at every stage.
- `LC_ALL=C` sorted iteration.
- `ar -D`, `--build-id=none`, no embedded paths.
- `thredr verify` re-builds in a fresh workspace and compares bytes.

### Ergonomics
- `thredr completion bash|zsh|fish` — shell completion generator.
- `thredr demo` — scaffolds, builds, scans, and verifies in one
  command. Demonstrable value in ~5 seconds.
- `thredr cache` — show stats; `thredr cache prune` — remove old
  or excess entries from the global compile cache.
- `--json` output on `thredr inspect`, `thredr surface scan`,
  `thredr doctor` for tooling integration.
