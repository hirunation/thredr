# thredr

Super-object and library foundry. Deterministic C artifact compilation
with surface auditing, provenance receipts, and signed attestations.

```
.c / .ll / .bc  ──►  thredr build  ──►  one artifact  +  surface  +  receipt
                                         (.o | .a | .so)   (locked)    (SLSA)
```

A thredr build is one motion: compile, link, scan the exported symbol
surface, write a human-readable receipt and a SLSA v1.0 in-toto
attestation. Re-running the same build on a different machine produces
the same bytes.

## Why thredr?

Linking objects and optimizing them should be as easy as managing
threads — and equally as scalable. thredr is designed to enable a new
workflow class where `.bc` and `.ll` files are first-class material,
not just intermediate noise: a foundation that covers both machine
understanding (the bitcode the optimizer consumes) and human
understanding (the textual IR you can read and diff).

The shape that lets that happen — every artifact carrying a hashed
surface and a signed receipt — is what's shipped today.

## 30 seconds, end to end

```sh
thredr demo
```

That single command scaffolds, builds, scans the exported surface,
verifies byte-identical re-build, bundles a release directory, and
cleans up. Everything below this line, in one motion, with nothing
left in your filesystem. Run `thredr demo --keep` to inspect the
workspace afterwards.

## Quickstart

```sh
make install                         # /usr/local/bin/thredr
thredr doctor                        # verify the toolchain

thredr init my-lib && cd my-lib      # scaffold thredr.toml + materials/
thredr build --type=static           # → build/libmy-lib.a + receipt

thredr surface show build/libmy-lib.a
thredr surface lock  build/libmy-lib.a
thredr verify        build/libmy-lib.a   # bit-identical re-build
thredr release --version=1.0.0 build/libmy-lib.a
```

No dependencies beyond a POSIX shell and a C toolchain. `thredr doctor`
will tell you what's missing.

## Commands

| command      | what it does |
|---|---|
| `doctor`     | verify the toolchain; `--explain`, `--fix`, `--json` |
| `init`       | scaffold a new project (thredr.toml + sample materials) |
| `demo`       | run a full scaffold → build → verify → release in a tmpdir |
| `build`      | compile materials into an artifact (object \| static \| shared) |
| `surface`    | scan, show, diff, lock, or verify the exported symbol surface |
| `link`       | act on already-built artifacts: compose, wrap, restrict, split |
| `diff`       | compare two artifacts (size, sections, members, surface) |
| `inspect`    | read surface + metadata from an existing artifact (`--json`) |
| `verify`     | re-run a build in a fresh workspace and prove byte-identity |
| `release`    | bundle artifact + receipt + surface for distribution |
| `cache`      | inspect or prune the global compile cache |
| `completion` | emit shell completion (bash \| zsh \| fish) |
| `clean`      | remove `.thredr/` state and build outputs |

`thredr help <command>` gives per-command detail. Every script in
`libexec/` is plain POSIX shell — `cat libexec/thredr-<command>` to
see exactly what it does.

### Shell completion

```sh
source <(thredr completion bash)                                   # current shell
thredr completion bash > /etc/bash_completion.d/thredr             # system-wide
thredr completion zsh  > "${fpath[1]}/_thredr"
thredr completion fish > ~/.config/fish/completions/thredr.fish
```

### Release bundling

```sh
thredr release --version=1.2.3 build/libfoo.a
# → release/foo-1.2.3/{libfoo.a, *.surface, *.receipt.txt, *.slsa.json, MANIFEST.txt}

thredr release --version=1.2.3 --archive build/libfoo.a
# → also writes release/foo-1.2.3.tar.gz (deterministic)
```

### Comparing two builds

```sh
thredr diff build/libfoo-v1.a build/libfoo-v2.a
# exit 0 = same surface, 1 = additive, 2 = breaking
# --strict promotes 1 → 2 (CI-friendly)
```

### Cache hygiene

```sh
thredr cache                          # show stats (count, size, age)
thredr cache prune                    # remove entries older than 30 days
thredr cache prune --max-size=100M    # prune oldest until ≤ 100 MB
thredr cache prune --all              # wipe entirely
```

## The four contract files

| file              | role |
|---|---|
| `*.surface`       | one symbol per line, sorted; what the artifact exports |
| `*.surface.lock`  | the contract — diffs against future surfaces (exit 0/1/2 = none/additive/breaking) |
| `*.receipt.txt`   | human-readable build record (profile, toolchain, inputs, output hash) |
| `*.slsa.json`     | SLSA v1.0 in-toto attestation; cosign-signable, sigstore-verifiable |

A built artifact carries all four. Together they make the artifact
self-describing: identity, contract, provenance, attestation.

## Profiles

| profile        | what it produces |
|---|---|
| `default`      | portable, hardened, PIC, hidden visibility |
| `debug`        | unoptimized, full symbols, frame pointers preserved |
| `freestanding` | no libc, no runtime, pure computation |

Layered configuration, highest precedence first:

1. CLI flags         `--profile=debug`
2. Environment       `THREDR_PROFILE=debug`
3. `./thredr.toml`   `[build] profile = "debug"`
4. Profile defaults  `share/profiles/<name>.env`

## Install

```sh
make install                # installs to /usr/local/{bin,libexec,share}
make install PREFIX=$HOME/.local
make uninstall

make tarball                # dist/thredr-<version>.tar.gz
```

Standard FHS layout. No system-wide state; per-project state lives in
`.thredr/` next to your sources. The global compile cache lives at
`$XDG_CACHE_HOME/thredr` and is managed via `thredr cache`.

## Determinism guarantees

- `ar -D` (timestamps=0, uid=0, gid=0, mode=644) for static archives
- `SOURCE_DATE_EPOCH` honored at every stage
- `LC_ALL=C` sorted material enumeration
- `--build-id=none`, `-Wl,--gc-sections`, no embedded paths
- `thredr verify` re-runs in a fresh workspace and `cmp`s the bytes
- `thredr release --archive` produces byte-identical `.tar.gz` bundles

Drift is a bug, not a warning.

## Versioning

`1.NNNN`, advancing by `+0.0001` per release. `bin/thredr` carries
the canonical version string; `make version` prints it.

## Repository layout

```
thredr/
  README.md         this file
  CLAUDE.md         development notes (contributor-facing)
  CONTRIBUTING.md   how to file issues, run tests, submit changes
  CHANGELOG.md      release history
  LICENSE           Apache-2.0
  Makefile          check · lint · test · fmt · install · tarball
  .shellcheckrc     lint policy
  .editorconfig     editor consistency
  bin/thredr        dispatcher
  libexec/          ~33 thredr-* sub-commands, plain POSIX sh
  share/profiles/   default · debug · freestanding
  test/             bats suite
```

## License

Apache License 2.0. See [`LICENSE`](LICENSE).
