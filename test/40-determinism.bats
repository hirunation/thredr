#!/usr/bin/env bats
load helper

setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    thredr init >/dev/null
}

teardown() { cd /; rm -rf "$TEST_TMP"; }

@test "determinism: two consecutive builds produce identical bytes" {
    thredr build --type=shared >/dev/null
    sha1=$(sha256sum build/libhello.so.0.1.0 | awk '{print $1}')
    rm -rf build .thredr
    thredr build --type=shared >/dev/null
    sha2=$(sha256sum build/libhello.so.0.1.0 | awk '{print $1}')
    [ "$sha1" = "$sha2" ]
}

@test "verify: roundtrip exits 0 (DETERMINISTIC)" {
    thredr build --type=shared >/dev/null
    run thredr verify build/libhello.so.0.1.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"DETERMINISTIC"* ]]
}
