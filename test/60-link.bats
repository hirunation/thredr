#!/usr/bin/env bats
load helper

# Build two distinct static libraries (alpha + beta) in the test tmpdir.
# Each gets its own materials directory and its own .thredr state so the
# obj cache doesn't bleed between them.
setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/thredr.test.XXXXXXXX")"
    cd "$TEST_TMP"

    mkdir -p src_alpha src_beta build
    cat > src_alpha/a.c <<'EOF'
int alpha_export(int x) { return x + 1; }
int alpha_public(int x) { return x * 2; }
EOF
    cat > src_beta/b.c <<'EOF'
int beta_export(int x) { return x - 1; }
int beta_public(int x) { return x + 100; }
EOF

    # Build alpha with a clean state dir.
    THREDR_STATE_DIR="$TEST_TMP/.thredr-alpha" \
        thredr build --type=static --materials=./src_alpha \
                     --output=./build --name=alpha >/dev/null

    # Build beta with a different state dir so the object cache doesn't mix.
    THREDR_STATE_DIR="$TEST_TMP/.thredr-beta" \
        thredr build --type=static --materials=./src_beta \
                     --output=./build --name=beta >/dev/null

    [ -f ./build/libalpha.a ] || { echo "alpha build failed" >&2; return 1; }
    [ -f ./build/libbeta.a  ] || { echo "beta build failed"  >&2; return 1; }
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

# ----- compose ---------------------------------------------------------------

@test "link compose: fuses two static archives" {
    run thredr link compose --output=./build/libfused.a \
                            ./build/libalpha.a ./build/libbeta.a
    [ "$status" -eq 0 ]
    assert_file ./build/libfused.a

    # Surface is the union.
    run thredr surface scan ./build/libfused.a
    [[ "$output" == *"alpha_export"* ]]
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" == *"beta_export"*  ]]
    [[ "$output" == *"beta_public"*  ]]
}

@test "link compose: writes a receipt chaining all inputs" {
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null
    assert_file .thredr/receipts/libfused.a.receipt.txt
    grep -q 'link compose' .thredr/receipts/libfused.a.receipt.txt
    grep -q 'libalpha.a'   .thredr/receipts/libfused.a.receipt.txt
    grep -q 'libbeta.a'    .thredr/receipts/libfused.a.receipt.txt
}

@test "link compose: deterministic (same inputs → same bytes)" {
    thredr link compose --output=./build/r1.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null
    sha1=$(sha256sum ./build/r1.a | awk '{print $1}')
    thredr link compose --output=./build/r1.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null
    sha2=$(sha256sum ./build/r1.a | awk '{print $1}')
    [ "$sha1" = "$sha2" ]
}

@test "link compose: rejects shared libraries" {
    run thredr link compose --output=./build/x.a \
                            ./build/libalpha.a /usr/lib/x86_64-linux-gnu/libc.so.6
    [ "$status" -ne 0 ]
    [[ "$output" == *"shared libraries cannot be composed"* ]]
}

# ----- wrap ------------------------------------------------------------------

@test "link wrap: writes a foreign-input receipt" {
    run thredr link wrap --as-version=1.0.0 --origin=vendor-test --license=MIT \
                         ./build/libalpha.a
    [ "$status" -eq 0 ]
    assert_file .thredr/receipts/libalpha.a.receipt.txt
    grep -q 'link wrap'        .thredr/receipts/libalpha.a.receipt.txt
    grep -q 'external/foreign' .thredr/receipts/libalpha.a.receipt.txt
    grep -q 'vendor-test'      .thredr/receipts/libalpha.a.receipt.txt
}

@test "link wrap --seal: locks the surface" {
    thredr link wrap --seal ./build/libalpha.a >/dev/null
    assert_file .thredr/receipts/libalpha.a.surface.lock
}

@test "link wrap --seal: re-wrap matching the lock succeeds" {
    thredr link wrap --seal ./build/libalpha.a >/dev/null
    run thredr link wrap ./build/libalpha.a
    [ "$status" -eq 0 ]
}

@test "link wrap --seal: re-wrap with drifted surface fails without --accept-change" {
    # Wrap+seal libalpha.a, then point the wrap at a different artifact
    # whose surface differs. The lock file was written under libalpha.a's
    # name; re-wrapping libalpha.a in this test should match. To force a
    # drift we'd need to mutate libalpha.a — which 'thredr link restrict'
    # does cleanly. Test that path.
    thredr link wrap --seal ./build/libalpha.a >/dev/null
    # Restrict libalpha.a in place to drop alpha_public.
    printf 'alpha_export T\n' > public.surface
    thredr link restrict --surface=public.surface \
                         --output=./build/libalpha.a \
                         ./build/libalpha.a >/dev/null
    run thredr link wrap ./build/libalpha.a
    [ "$status" -eq 2 ]
    [[ "$output" == *"differs from sealed lock"* ]]
}

# ----- restrict --------------------------------------------------------------

@test "link restrict: trims the exported surface" {
    printf 'alpha_export T\n' > public.surface
    run thredr link restrict --surface=public.surface \
                             --output=./build/libalpha-public.a \
                             ./build/libalpha.a
    [ "$status" -eq 0 ]
    run thredr surface scan ./build/libalpha-public.a
    [[ "$output" == *"alpha_export"* ]]
    [[ "$output" != *"alpha_public"* ]]
}

@test "link restrict: idempotent (re-restrict → same bytes)" {
    printf 'alpha_export T\n' > public.surface
    thredr link restrict --surface=public.surface \
                         --output=./build/r1.a ./build/libalpha.a >/dev/null
    sha1=$(sha256sum ./build/r1.a | awk '{print $1}')
    thredr link restrict --surface=public.surface \
                         --output=./build/r1.a ./build/libalpha.a >/dev/null
    sha2=$(sha256sum ./build/r1.a | awk '{print $1}')
    [ "$sha1" = "$sha2" ]
}

@test "link restrict --strict: fails when spec requests a missing symbol" {
    printf 'alpha_export    T\nnonexistent_fn  T\n' > public.surface
    run thredr link restrict --surface=public.surface --strict \
                             --output=./build/x.a ./build/libalpha.a
    [ "$status" -ne 0 ]
    [[ "$output" == *"nonexistent_fn"* ]]
}

# ----- split -----------------------------------------------------------------

@test "link split: partitions one artifact into N along a manifest" {
    # Compose first, then split the fused artifact.
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null

    cat > split.manifest <<'EOF'
[exports]
alpha_export
beta_export

[publics]
alpha_public
beta_public
EOF
    run thredr link split --manifest=split.manifest \
                          --output-dir=./parts \
                          ./build/libfused.a
    [ "$status" -eq 0 ]
    assert_file ./parts/fused-exports.a
    assert_file ./parts/fused-publics.a

    # Exports partition should have *_export and not *_public.
    run thredr surface scan ./parts/fused-exports.a
    [[ "$output" == *"alpha_export"* ]]
    [[ "$output" == *"beta_export"*  ]]
    [[ "$output" != *"alpha_public"* ]]
    [[ "$output" != *"beta_public"*  ]]
}

@test "link split: supports shell globs in the manifest" {
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null

    cat > split.manifest <<'EOF'
[alphas]
alpha_*

[betas]
beta_*
EOF
    run thredr link split --manifest=split.manifest \
                          --output-dir=./parts \
                          ./build/libfused.a
    [ "$status" -eq 0 ]

    run thredr surface scan ./parts/fused-alphas.a
    [[ "$output" == *"alpha_export"* ]]
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" != *"beta_"* ]]
}

@test "link split --strict: fails when symbols are uncovered" {
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null

    cat > split.manifest <<'EOF'
[partial]
alpha_export
EOF
    run thredr link split --manifest=split.manifest --strict \
                          --output-dir=./parts \
                          ./build/libfused.a
    [ "$status" -ne 0 ]
    [[ "$output" == *"not in any partition"* ]]
}

# ----- dispatcher ------------------------------------------------------------

@test "link: top-level help lists all four operations" {
    run thredr link --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"compose"*  ]]
    [[ "$output" == *"wrap"*     ]]
    [[ "$output" == *"restrict"* ]]
    [[ "$output" == *"split"*    ]]
}

@test "link: unknown subcommand errors" {
    run thredr link nonsense
    [ "$status" -ne 0 ]
    [[ "$output" == *"unknown subcommand"* ]]
}
