# _common.sh — shared helpers for every thredr script.
# Sourced, never executed. POSIX sh only. No bashisms.
#
# Every helper is prefixed _ so it will not collide with user vars/funcs.
# If you cat this file you should understand the entire helper surface.

# ----- output style -----------------------------------------------------------
# Colors are auto-disabled when stdout is not a tty or NO_COLOR is set.
# https://no-color.org/ — conform.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    _C_RESET=$(printf '\033[0m')
    _C_DIM=$(printf '\033[2m')
    _C_BOLD=$(printf '\033[1m')
    _C_RED=$(printf '\033[31m')
    _C_GREEN=$(printf '\033[32m')
    _C_YELLOW=$(printf '\033[33m')
    _C_BLUE=$(printf '\033[34m')
    _C_ORANGE=$(printf '\033[38;5;208m')  # hot metal
else
    _C_RESET=""; _C_DIM=""; _C_BOLD=""
    _C_RED=""; _C_GREEN=""; _C_YELLOW=""; _C_BLUE=""; _C_ORANGE=""
fi

# ----- logging ----------------------------------------------------------------
# _die and _warn go to stderr (they are not part of normal output).
# _log/_ok/_bad/_skip go to stdout — they ARE the user-facing output. Mixing
# them with stderr makes the terminal race (line-buffered stdout vs
# unbuffered stderr) and shuffles the report visually.
#
# Scripts that emit data on stdout (e.g. thredr-surface-scan) should not call
# _log/_ok directly; they should either suppress logs or route them to &2
# inline. The default is "stdout is for humans".

_die() {
    printf '%sthredr: %s%s\n' "$_C_RED" "$*" "$_C_RESET" >&2
    exit 1
}

_warn() {
    printf '%sthredr: warning: %s%s\n' "$_C_YELLOW" "$*" "$_C_RESET" >&2
}

_log() {
    # Stage banner: "[stage] message"
    _stage="${THREDR_STAGE:-thredr}"
    printf '%s[%s]%s %s\n' "$_C_DIM" "$_stage" "$_C_RESET" "$*"
}

_ok() {
    printf '  %s✓%s %s\n' "$_C_GREEN" "$_C_RESET" "$*"
}

_bad() {
    printf '  %s✗%s %s\n' "$_C_RED" "$_C_RESET" "$*"
}

_skip() {
    printf '  %s•%s %s%s%s\n' "$_C_DIM" "$_C_RESET" "$_C_DIM" "$*" "$_C_RESET"
}

# ----- platform helpers -------------------------------------------------------

# _have CMD -> exit 0 if CMD is on PATH
_have() {
    command -v "$1" >/dev/null 2>&1
}

# _require CMD [HINT] -> die if CMD is missing, with optional install hint
_require() {
    if ! _have "$1"; then
        if [ -n "${2:-}" ]; then
            _die "$1 not found in PATH ($2)"
        else
            _die "$1 not found in PATH"
        fi
    fi
}

# _os -> linux | darwin | freebsd | unknown
_os() {
    case "$(uname -s 2>/dev/null)" in
        Linux)   printf 'linux\n' ;;
        Darwin)  printf 'darwin\n' ;;
        FreeBSD) printf 'freebsd\n' ;;
        *)       printf 'unknown\n' ;;
    esac
}

# ----- portable cross-platform shims ------------------------------------------

# _sha256 FILE -> 64-char hex digest, no filename
_sha256() {
    if _have sha256sum; then
        sha256sum "$1" | awk '{print $1}'
    elif _have shasum; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        _die "no sha256 tool found (need sha256sum or shasum)"
    fi
}

# _hash_stream -> read stdin, emit 64-char hex digest
_hash_stream() {
    if _have sha256sum; then
        sha256sum | awk '{print $1}'
    elif _have shasum; then
        shasum -a 256 | awk '{print $1}'
    else
        _die "no sha256 tool found (need sha256sum or shasum)"
    fi
}

# _filesize FILE -> byte count
_filesize() {
    if _have stat; then
        # Try GNU first, then BSD, then a portable fallback.
        stat -c%s "$1" 2>/dev/null \
            || stat -f%z "$1" 2>/dev/null \
            || wc -c <"$1" | awk '{print $1}'
    else
        wc -c <"$1" | awk '{print $1}'
    fi
}

# _realpath PATH -> absolute, symlinks resolved (portable enough)
_realpath() {
    # macOS lacks readlink -f and realpath; fall back to a directory walk.
    if _have realpath; then
        realpath "$1" 2>/dev/null && return 0
    fi
    if _have readlink && readlink -f "$1" >/dev/null 2>&1; then
        readlink -f "$1"
        return 0
    fi
    # Portable fallback: cd to dir, then prepend basename.
    _rp_dir=$(dirname "$1")
    _rp_base=$(basename "$1")
    (cd "$_rp_dir" 2>/dev/null && printf '%s/%s\n' "$(pwd -P)" "$_rp_base")
}

# _tmp -> path to a freshly created temp file; caller is responsible for cleanup
_tmp() {
    # Honor TMPDIR if set, else /tmp. mktemp template avoids predictable names.
    mktemp "${TMPDIR:-/tmp}/thredr.XXXXXXXX"
}

# _tmpdir -> path to a freshly created temp directory
_tmpdir() {
    mktemp -d "${TMPDIR:-/tmp}/thredr.XXXXXXXX"
}

# _atomic_mv SRC DST -> mv that is atomic on same filesystem
_atomic_mv() {
    mv -f "$1" "$2"
}

# ----- determinism ------------------------------------------------------------
# Honor SOURCE_DATE_EPOCH everywhere. https://reproducible-builds.org/
: "${SOURCE_DATE_EPOCH:=$(date -u +%s 2>/dev/null || echo 0)}"
export SOURCE_DATE_EPOCH

# _utc_iso [EPOCH] -> 2026-05-22T11:30:00Z (from SOURCE_DATE_EPOCH if no arg)
_utc_iso() {
    _epoch="${1:-$SOURCE_DATE_EPOCH}"
    # GNU date and BSD date differ; try both.
    date -u -d "@$_epoch" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
        || date -u -r "$_epoch" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
        || printf '1970-01-01T00:00:00Z\n'
}

# Force POSIX locale and stable umask for every script.
export LC_ALL=C
umask 022
