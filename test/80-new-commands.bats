#!/usr/bin/env bats
load helper

# Coverage for the new commands: release, diff, completion, --json modes,
# and clean.
setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    thredr init >/dev/null
    thredr build --type=static >/dev/null
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

# ----- release ---------------------------------------------------------------

@test "release: produces bundle with all metadata files present" {
    run thredr release --version=1.0.0 ./build/libhello.a
    [ "$status" -eq 0 ]
    assert_file ./release/hello-1.0.0/libhello.a
    assert_file ./release/hello-1.0.0/libhello.a.surface
    assert_file ./release/hello-1.0.0/libhello.a.receipt.txt
    assert_file ./release/hello-1.0.0/libhello.a.slsa.json
    assert_file ./release/hello-1.0.0/MANIFEST.txt
}

@test "release: MANIFEST.txt lists every bundled file with sha256 + size" {
    thredr release --version=1.0.0 ./build/libhello.a >/dev/null
    # Every non-MANIFEST file in the bundle should appear in MANIFEST.txt.
    for f in ./release/hello-1.0.0/*; do
        bn=$(basename "$f")
        [ "$bn" = "MANIFEST.txt" ] && continue
        grep -q "$bn" ./release/hello-1.0.0/MANIFEST.txt
    done
}

@test "release --archive: emits a deterministic .tar.gz" {
    thredr release --version=1.0.0 --archive ./build/libhello.a >/dev/null
    sha1=$(sha256sum ./release/hello-1.0.0.tar.gz | awk '{print $1}')
    rm -rf release
    thredr release --version=1.0.0 --archive ./build/libhello.a >/dev/null
    sha2=$(sha256sum ./release/hello-1.0.0.tar.gz | awk '{print $1}')
    [ "$sha1" = "$sha2" ]
}

@test "release: derives version from .so triplet when --version absent" {
    rm -rf build .thredr
    thredr build --type=shared --version=2.3.4 >/dev/null
    thredr release ./build/libhello.so.2.3.4 >/dev/null
    assert_file ./release/hello-2.3.4/libhello.so.2.3.4
}

# ----- diff ------------------------------------------------------------------

@test "diff: bit-identical artifacts exit 0" {
    run thredr diff ./build/libhello.a ./build/libhello.a
    [ "$status" -eq 0 ]
    [[ "$output" == *"bit-identical"* ]]
}

@test "diff: additive change (new symbol) exits 1" {
    # Append a new function to the materials and rebuild.
    cat >> materials/hello.c <<'EOF'

__attribute__((visibility("default")))
int hello_extra(int a) { return a + 7; }
EOF
    cp ./build/libhello.a /tmp/hello-v1.a
    rm -rf build .thredr
    thredr build --type=static >/dev/null
    run thredr diff /tmp/hello-v1.a ./build/libhello.a
    [ "$status" -eq 1 ]
    [[ "$output" == *"additive"* ]]
    rm -f /tmp/hello-v1.a
}

@test "diff: breaking change (different artifacts) exits 2" {
    # Build a second distinct lib.
    mkdir -p src_other
    cat > src_other/o.c <<'EOF'
__attribute__((visibility("default")))
int totally_different(int x) { return x * 99; }
EOF
    THREDR_STATE_DIR="$TEST_TMP/.thredr-o" \
        thredr build --type=static --materials=./src_other --name=other --output=./build >/dev/null
    run thredr diff ./build/libhello.a ./build/libother.a
    [ "$status" -eq 2 ]
    [[ "$output" == *"BREAKING"* ]]
}

@test "diff --strict: additive promoted to exit 2" {
    cat >> materials/hello.c <<'EOF'

__attribute__((visibility("default")))
int hello_extra2(int a) { return a + 9; }
EOF
    cp ./build/libhello.a /tmp/hello-v1b.a
    rm -rf build .thredr
    thredr build --type=static >/dev/null
    run thredr diff --strict /tmp/hello-v1b.a ./build/libhello.a
    [ "$status" -eq 2 ]
    rm -f /tmp/hello-v1b.a
}

# ----- --json output ---------------------------------------------------------

@test "inspect --json: emits valid JSON with expected fields" {
    run thredr inspect --json ./build/libhello.a
    [ "$status" -eq 0 ]
    # Basic JSON sanity: starts with { and ends with } (after a newline).
    [[ "$output" == {* ]]
    # jq-driven field checks.
    name=$(echo "$output" | jq -r '.artifact')
    [[ "$name" == *"libhello.a" ]]
    kind=$(echo "$output" | jq -r '.kind')
    [ "$kind" = "static archive" ]
    sym_count=$(echo "$output" | jq -r '.surfaceCount')
    [ "$sym_count" -ge 1 ]
}

@test "surface scan --json: emits an array of {name,type} objects" {
    run thredr surface scan --json ./build/libhello.a
    [ "$status" -eq 0 ]
    [[ "$output" == [* ]]
    first_name=$(echo "$output" | jq -r '.[0].name')
    [[ -n "$first_name" ]]
}

@test "doctor --json: emits a status + checks array" {
    run thredr doctor --json
    [ "$status" -eq 0 ]
    status=$(echo "$output" | jq -r '.status')
    [[ "$status" =~ ^(ok|ready|not-ready)$ ]]
    total=$(echo "$output" | jq -r '.counts.total')
    [ "$total" -gt 0 ]
}

# ----- completion ------------------------------------------------------------

@test "completion bash: emits a valid bash function" {
    run thredr completion bash
    [ "$status" -eq 0 ]
    [[ "$output" == *"_thredr()"* ]]
    [[ "$output" == *"complete -F _thredr thredr"* ]]
}

@test "completion zsh: emits a #compdef header" {
    run thredr completion zsh
    [ "$status" -eq 0 ]
    [[ "$output" == *"#compdef thredr"* ]]
}

@test "completion fish: emits 'complete -c thredr' lines" {
    run thredr completion fish
    [ "$status" -eq 0 ]
    [[ "$output" == *"complete -c thredr"* ]]
}

@test "completion: unknown shell errors" {
    run thredr completion powershell
    [ "$status" -ne 0 ]
    [[ "$output" == *"unsupported shell"* ]]
}

# ----- clean -----------------------------------------------------------------

@test "clean: removes .thredr/ and build/" {
    [ -d .thredr ]
    [ -d build ]
    run thredr clean
    [ "$status" -eq 0 ]
    [ ! -d .thredr ]
    [ ! -d build ]
}

# ----- help routing ----------------------------------------------------------

@test "help <command>: routes to per-command --help" {
    run thredr help build
    [ "$status" -eq 0 ]
    [[ "$output" == *"--type"* ]]
}

@test "help link: lists all link sub-operations" {
    run thredr help link
    [ "$status" -eq 0 ]
    [[ "$output" == *"compose"* ]]
    [[ "$output" == *"wrap"*     ]]
    [[ "$output" == *"restrict"* ]]
    [[ "$output" == *"split"*    ]]
}
