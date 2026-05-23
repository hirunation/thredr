# Contributing to thredr

Thank you for the interest. thredr is small on purpose, and that
constraint shapes how contributions land.

## Filing an issue

Before opening one, please:

- Run `thredr doctor` and include its output if it's environment-related.
- Provide the smallest reproducer you can — a `.c` file and the exact
  `thredr` invocation that surprised you.
- Note your version: `thredr --version`.

## Local development

```sh
make check        # shellcheck + bats
make lint         # shellcheck only
make test         # bats only
make fmt          # shfmt -i 4 -ln posix -w
make doctor       # bin/thredr doctor self-check
```

All three of `shellcheck`, `bats`, `shfmt` skip cleanly if missing,
but a green `make check` is the bar before any PR.

## Conventions

The discipline lives in [`CLAUDE.md`](CLAUDE.md). The short version:

- POSIX `/bin/sh` only. No bashisms.
- `cat libexec/thredr-<name>` should explain what the script does.
  Reach for inline comments only when *why* is non-obvious.
- One script per stage. Errors via `_die`, logs via `_log`.
- Determinism is non-negotiable. Sort with `LC_ALL=C`. Honor
  `SOURCE_DATE_EPOCH`. Never embed wall-clock time in artifacts.
- New commands need:
  1. `libexec/thredr-<name>` with `--help` as the first case branch
  2. A row in `libexec/thredr-help`
  3. A bats test file (or new tests in an existing file)
  4. `make check` green

## Pull requests

- Branch from `main`.
- One topic per PR. Refactors separate from features.
- Include test coverage for new behavior, regression tests for fixes.
- Update `CHANGELOG.md` under the `[Unreleased]` section (or open one).
- Keep commit messages tight: imperative subject line, optional body.

## Style note

"thredr" is always lowercase — including at the start of sentences
and headings. It's intentional.

## License

By contributing you agree your contribution is licensed under the
Apache License 2.0, the same terms as the rest of the project.
