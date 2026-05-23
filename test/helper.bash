# helper.bash — shared setup for every bats file.
# Sourced via `load helper` at the top of each .bats file.

# THREDR_HOME comes from the Makefile (or the user's env when invoking bats directly).
: "${THREDR_HOME:?THREDR_HOME must be set (use 'make test' or set it yourself)}"

# Make 'thredr' resolve to this checkout, not whatever is installed.
export PATH="$THREDR_HOME/bin:$PATH"

# Each test gets a fresh tmpdir as cwd.
setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

# Sanity assertion helpers.
assert_file()    { [ -f "$1" ] || { echo "missing file: $1" >&2; return 1; }; }
assert_exec()    { [ -x "$1" ] || { echo "not executable: $1" >&2; return 1; }; }
assert_symlink() { [ -L "$1" ] || { echo "not a symlink: $1" >&2; return 1; }; }
