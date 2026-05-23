#!/usr/bin/env bats
load helper

setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"
    thredr init >/dev/null
    thredr build --type=shared >/dev/null
}

teardown() { cd /; rm -rf "$TEST_TMP"; }

@test "inspect: reads soname for shared lib" {
    run thredr inspect build/libhello.so.0.1.0
    [ "$status" -eq 0 ]
    [[ "$output" == *"shared library"* ]]
    [[ "$output" == *"libhello.so.0"* ]]
}

@test "inspect: shows thredr metadata when sibling receipts exist" {
    run thredr inspect build/libhello.so.0.1.0
    [[ "$output" == *"thredr metadata"* ]]
    [[ "$output" == *".receipt.txt"* ]]
    [[ "$output" == *".slsa.json"* ]]
}
