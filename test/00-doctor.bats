#!/usr/bin/env bats
load helper

@test "doctor: runs and exits 0 on a sane sandbox" {
    run thredr doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *"THREDR DOCTOR"* ]]
    [[ "$output" == *"Toolchain"* ]]
    [[ "$output" == *"Data plane"* ]]
}

@test "doctor: --explain adds reason text" {
    run thredr doctor --explain
    [ "$status" -eq 0 ]
    [[ "$output" == *"C compiler driver"* ]]
}

@test "doctor: --help exits 0 with usage" {
    run thredr doctor --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: thredr doctor"* ]]
}
