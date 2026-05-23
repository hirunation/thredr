# thredr — development notes

For LLMs and humans working in this repo. The tool's user-facing
documentation lives in `README.md` and in `thredr help <command>`.

## Layout

```
bin/thredr                   ~50-line POSIX sh dispatcher
libexec/_common.sh           shared helpers (_log, _die, _sha256, _utc_iso, …)
libexec/thredr-env           env loader (toml → env, profile resolution)
libexec/thredr-<command>     one per user-facing command
share/profiles/<name>.env    flag bundles + labels
test/<NN>-<topic>.bats       bats integration tests
```

Everything is POSIX `/bin/sh`. No bashisms. shellcheck-clean.

## Conventions

- **One script, one stage.** A script does its stage and exec's into
  the next, or returns. No long pipelines inside one script.
- **`cat libexec/thredr-<x>` should explain the stage.** If a reader
  needs comments to follow the flow, the script is too clever.
- **Flag parsing is `case` over `$1`,** with `--flag=value` form
  preferred. No `getopts`. No long-option-only-with-space ambiguity.
- **Errors via `_die`,** logs via `_log` (both in `_common.sh`).
  No `printf 1>&2 ; exit 1` open-coded.
- **State writes go under `${THREDR_STATE_DIR}`** (default `.thredr/`).
  Receipts under `.thredr/receipts/`. Compiled objects under
  `.thredr/objects/`.
- **Deterministic output everywhere.** Sort with `LC_ALL=C sort`.
  Honor `SOURCE_DATE_EPOCH`. Never embed wall-clock time in artifacts.

## Adding a command

1. Create `libexec/thredr-<name>`, executable, `#!/bin/sh`, `set -eu`.
2. Source `_common.sh` and (if it needs profile/env) `thredr-env`.
3. Implement `--help` as the first `case` branch.
4. Add a row to `bin/thredr help`'s table (in `libexec/thredr-help`).
5. Add `test/<NN>-<name>.bats` covering at least one happy path and
   one failure mode.
6. Run `make check` (lint + test). Both must be green.

For namespace commands (multiple sub-actions under one verb — see
`thredr surface` or `thredr link`), the dispatcher script handles
`--help` and routes to `thredr-<verb>-<sub>` scripts.

## Build, test, install

```sh
make            # alias for 'make check'
make check      # shellcheck + bats
make lint       # shellcheck only
make test       # bats only
make fmt        # shfmt -i 4 -ln posix -w
make doctor     # bin/thredr doctor
make install    # PREFIX=/usr/local by default
make tarball    # dist/thredr-<version>.tar.gz
```

`shellcheck`, `bats`, and `shfmt` skip cleanly if not installed.
`make check` should be green before any release tag.

## Versioning

`THREDR_VERSION` is exported in `bin/thredr`. Bump it there; the
Makefile reads it for `make tarball`. SemVer:

- patch: bug fixes, internal refactors invisible to user
- minor: new commands, new flags, backward-compatible behavior
- major: surface contract changes, removed flags, output-format breaks

`CHANGELOG.md` records every release.

## Style

- **"thredr" is always lowercase** — even at the start of a sentence,
  in headings, in commit messages. It's a deliberate aesthetic choice.
  Don't capitalize it in copy.
- Per-script `--help` text wraps at 80 columns and reads like a
  reference page, not a tutorial.
- Receipts are bordered with `─` (U+2500), section headers indented
  by two spaces, fields padded with `%-12s` (or wider where needed).
- Colors come from `_C_*` variables in `_common.sh`; honor `NO_COLOR`.

## What this file is not

- Not a tutorial — see `README.md`
- Not a command reference — see `thredr help <command>`
- Not a roadmap — the tool is feature-complete for its scope
