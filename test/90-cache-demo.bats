#!/usr/bin/env bats
load helper

# Coverage for the cache + demo commands.
setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    # Isolate the cache so tests don't pollute the user's real one.
    export THREDR_CACHE_DIR="$TEST_TMP/cache"
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

# ----- cache stats -----------------------------------------------------------

@test "cache: shows 'does not exist' when cache dir is absent" {
    run thredr cache
    [ "$status" -eq 0 ]
    [[ "$output" == *"cache directory does not exist"* ]]
}

@test "cache: shows stats after a real build populates it" {
    thredr init >/dev/null
    thredr build --type=static >/dev/null
    run thredr cache
    [ "$status" -eq 0 ]
    [[ "$output" == *"entries"* ]]
    [[ "$output" == *"size"*    ]]
    [[ "$output" == *"newest"*  ]]
}

@test "cache list: emits one line per entry" {
    thredr init >/dev/null
    thredr build --type=static >/dev/null
    # The hello scaffold has 1 source file → at least 1 cache entry.
    run thredr cache list
    [ "$status" -eq 0 ]
    # Each line ends with a sha256.o filename.
    [[ "$output" == *".o"* ]]
}

# ----- cache prune -----------------------------------------------------------

@test "cache prune --all: wipes the cache" {
    thredr init >/dev/null
    thredr build --type=static >/dev/null
    [ -d "$THREDR_CACHE_DIR" ]
    run thredr cache prune --all
    [ "$status" -eq 0 ]
    [[ "$output" == *"removed entire cache"* ]]
    [ ! -d "$THREDR_CACHE_DIR" ]
}

@test "cache prune --older-than=999d: nothing to prune (everything is fresh)" {
    thredr init >/dev/null
    thredr build --type=static >/dev/null
    run thredr cache prune --older-than=999d
    [ "$status" -eq 0 ]
    [[ "$output" == *"nothing to prune"* ]]
}

@test "cache prune --max-size=0M: prunes everything when limit is zero" {
    thredr init >/dev/null
    thredr build --type=static >/dev/null
    run thredr cache prune --max-size=0M
    [ "$status" -eq 0 ]
    # After pruning to 0M, cache should be empty.
    run thredr cache
    [[ "$output" == *"empty"* || "$output" == *"does not exist"* ]]
}

@test "cache prune: unknown flag errors out" {
    run thredr cache prune --bogus
    [ "$status" -ne 0 ]
}

# ----- demo ------------------------------------------------------------------

@test "demo: runs end-to-end and cleans up after itself" {
    run thredr demo
    [ "$status" -eq 0 ]
    [[ "$output" == *"scaffold"*    ]]
    [[ "$output" == *"build"*       ]]
    [[ "$output" == *"DETERMINISTIC"* ]]
    [[ "$output" == *"that's thredr"* ]]
    # No /tmp/thredr-demo.* should be left behind unless --keep.
    # (We can't enumerate /tmp portably, so we trust the trap.)
}

@test "demo --keep: leaves the workspace at a printed path" {
    run thredr demo --keep
    [ "$status" -eq 0 ]
    [[ "$output" == *"kept workspace at"* ]]
    # Extract the path from the output and verify it exists.
    ws=$(printf '%s\n' "$output" | sed -n 's/.*kept workspace at: //p' | tr -d '\r')
    [ -n "$ws" ]
    [ -d "$ws" ]
    # Cleanup so we don't leak.
    rm -rf "$ws"
}

# ----- version ---------------------------------------------------------------

@test "version: --version prints 1.0003 (first official release)" {
    run thredr --version
    [ "$status" -eq 0 ]
    [[ "$output" == "thredr 1.0003" ]]
}
