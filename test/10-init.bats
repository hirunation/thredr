#!/usr/bin/env bats
load helper

@test "init: scaffolds the expected files" {
    run thredr init
    [ "$status" -eq 0 ]
    assert_file thredr.toml
    assert_file materials/hello.c
    assert_file materials/hello.h
    assert_file surface.toml.example
    assert_file .gitignore
}

@test "init: refuses to clobber existing files" {
    thredr init >/dev/null
    run thredr init
    [ "$status" -ne 0 ]
    [[ "$output" == *"already exists"* ]]
}

@test "init: --force overrides clobber check" {
    thredr init >/dev/null
    run thredr init --force
    [ "$status" -eq 0 ]
}

@test "init: --name= changes scaffolded library name and filenames" {
    run thredr init --name=widget
    [ "$status" -eq 0 ]
    grep -q 'name    = "widget"' thredr.toml
    # The scaffolded source/header file paths now mirror the name.
    assert_file materials/widget.c
    assert_file materials/widget.h
    grep -q 'widget_add' materials/widget.h
    [ ! -f materials/hello.c ]
    [ ! -f materials/hello.h ]
}

@test "init: --name= rejects invalid C identifiers" {
    run thredr init --name="bad name"
    [ "$status" -ne 0 ]
    [[ "$output" == *"must be a valid C identifier"* ]]

    run thredr init --name="1starts-digit"
    [ "$status" -ne 0 ]
}
