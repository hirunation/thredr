#!/usr/bin/env bats
load helper

setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    thredr init >/dev/null
    thredr build --type=shared >/dev/null
    thredr surface lock build/libhello.so.0.1.0 >/dev/null
}

teardown() { cd /; rm -rf "$TEST_TMP"; }

@test "surface scan: emits <symbol> <type> lines" {
    run thredr surface scan build/libhello.so.0.1.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"hello_add T"* ]]
}

@test "surface verify: matches lock -> exit 0" {
    run thredr surface verify build/libhello.so.0.1.0
    [ "$status" -eq 0 ]
}

@test "surface verify: additive change -> exit 1" {
    cat >> materials/hello.c <<C_EOF
__attribute__((visibility("default")))
int hello_extra(int x) { return x + 1; }
C_EOF
    rm -rf build .thredr
    thredr build --type=shared >/dev/null 2>&1
    run thredr surface verify build/libhello.so.0.1.0
    [ "$status" -eq 1 ]
    [[ "$output" == *"added"* ]]
}

@test "surface verify --strict: additive change -> exit 2" {
    cat >> materials/hello.c <<C_EOF
__attribute__((visibility("default")))
int hello_extra(int x) { return x + 1; }
C_EOF
    rm -rf build .thredr
    thredr build --type=shared >/dev/null 2>&1
    run thredr surface verify --strict build/libhello.so.0.1.0
    [ "$status" -eq 2 ]
}

@test "surface diff: same surface -> exit 0" {
    run thredr surface diff surface.lock build/libhello.so.0.1.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"identical"* ]]
}
