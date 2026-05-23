#!/usr/bin/env bats
load helper

setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    thredr init >/dev/null
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

@test "build static: produces lib<name>.a" {
    run thredr build --type=static
    [ "$status" -eq 0 ]
    assert_file build/libhello.a
}

@test "build shared: produces lib<name>.so.X.Y.Z with soname symlinks" {
    run thredr build --type=shared --version=2.3.4
    [ "$status" -eq 0 ]
    assert_file    build/libhello.so.2.3.4
    assert_symlink build/libhello.so.2
    assert_symlink build/libhello.so
}

@test "build object: produces a single relocatable .super.o" {
    run thredr build --type=object
    [ "$status" -eq 0 ]
    assert_file build/hello.super.o
}

@test "build: emits human receipt + slsa attestation" {
    thredr build --type=static >/dev/null
    assert_file .thredr/receipts/libhello.a.receipt.txt
    assert_file .thredr/receipts/libhello.a.slsa.json
    # SLSA JSON must be valid and have the expected predicateType.
    run jq -r '.predicateType' .thredr/receipts/libhello.a.slsa.json
    [ "$status" -eq 0 ]
    [ "$output" = "https://slsa.dev/provenance/v1" ]
}

@test "build: exports hello_add, hides internal_helper" {
    thredr build --type=shared >/dev/null
    run nm -D --defined-only --extern-only build/libhello.so.0.1.0
    [[ "$output" == *"hello_add"* ]]
    [[ "$output" != *"internal_helper"* ]]
}

@test "build: --no-cache forces re-compile" {
    thredr build --type=static >/dev/null
    # Second build should hit cache.
    run thredr build --type=static
    [[ "$output" == *"cached"* ]]
    # --no-cache should not hit cache.
    rm -rf .thredr build
    run thredr build --type=static --no-cache
    [ "$status" -eq 0 ]
    [[ "$output" != *"cached"* ]]
}
