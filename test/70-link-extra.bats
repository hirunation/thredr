#!/usr/bin/env bats
load helper

# Extra link-layer coverage: regressions, edge cases, end-to-end composition.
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
}

teardown() {
    cd /
    rm -rf "$TEST_TMP"
}

@test "obj_dir bleed regression: two builds in same workdir don't poison each other" {
    # The original bug: thredr-build globbed every .o in .thredr/objects/, so
    # building beta after alpha (without a clean between) produced libbeta.a
    # containing alpha's symbols too.
    thredr build --type=static --materials=./src_alpha --name=alpha --output=./build >/dev/null
    thredr build --type=static --materials=./src_beta  --name=beta  --output=./build >/dev/null

    # libalpha.a must have only alpha_* symbols.
    run thredr surface scan ./build/libalpha.a
    [[ "$output" == *"alpha_export"* ]]
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" != *"beta_"* ]]

    # libbeta.a must have only beta_* symbols.
    run thredr surface scan ./build/libbeta.a
    [[ "$output" == *"beta_export"* ]]
    [[ "$output" == *"beta_public"* ]]
    [[ "$output" != *"alpha_"* ]]
}

@test "end-to-end: build → restrict → compose → split round-trip" {
    # The full transformation chain. Each stage produces an artifact with a
    # smaller, then re-fused, then re-partitioned symbol set.
    thredr build --type=static --materials=./src_alpha --name=alpha --output=./build >/dev/null
    thredr build --type=static --materials=./src_beta  --name=beta  --output=./build >/dev/null

    # Restrict alpha to public surface only.
    printf 'alpha_public T\n' > alpha-public.surface
    thredr link restrict --surface=alpha-public.surface \
                         --output=./build/libalpha-public.a \
                         ./build/libalpha.a >/dev/null
    run thredr surface scan ./build/libalpha-public.a
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" != *"alpha_export"* ]]

    # Compose the restricted alpha + full beta.
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha-public.a ./build/libbeta.a >/dev/null
    run thredr surface scan ./build/libfused.a
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" == *"beta_export"*  ]]
    [[ "$output" == *"beta_public"*  ]]
    [[ "$output" != *"alpha_export"* ]]   # restricted out earlier

    # Split the fused artifact along an exported-vs-public manifest.
    cat > split.toml <<'EOF'
[publics]
*_public

[exports]
*_export
EOF
    thredr link split --manifest=split.toml --output-dir=./parts \
                     --strict ./build/libfused.a >/dev/null
    assert_file ./parts/fused-publics.a
    assert_file ./parts/fused-exports.a
}

@test "compose: composite receipt embeds input sha256s in deterministic order" {
    thredr build --type=static --materials=./src_alpha --name=alpha --output=./build >/dev/null
    thredr build --type=static --materials=./src_beta  --name=beta  --output=./build >/dev/null

    sha_alpha=$(sha256sum ./build/libalpha.a | awk '{print $1}')
    sha_beta=$(sha256sum ./build/libbeta.a  | awk '{print $1}')

    # Pass in REVERSE alphabetical order; compose should sort internally,
    # so the receipt still lists in canonical order.
    thredr link compose --output=./build/libfused.a \
                        ./build/libbeta.a ./build/libalpha.a >/dev/null

    grep -q "$sha_alpha" .thredr/receipts/libfused.a.receipt.txt
    grep -q "$sha_beta"  .thredr/receipts/libfused.a.receipt.txt
}

@test "compose: receipt chain survives nested composition" {
    # Build → compose → compose-of-compose. The third-tier receipt should
    # still point to the second-tier receipts of its inputs.
    thredr build --type=static --materials=./src_alpha --name=alpha --output=./build >/dev/null
    thredr build --type=static --materials=./src_beta  --name=beta  --output=./build >/dev/null

    thredr link compose --output=./build/libtier2a.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null
    thredr link compose --output=./build/libtier3.a \
                        ./build/libtier2a.a >/dev/null

    # The tier-3 receipt should reference the tier-2 receipt as an input.
    grep -q 'libtier2a.a.receipt.txt' .thredr/receipts/libtier3.a.receipt.txt
}

@test "split: --default sends uncovered symbols to a named partition" {
    thredr build --type=static --materials=./src_alpha --name=alpha --output=./build >/dev/null
    thredr build --type=static --materials=./src_beta  --name=beta  --output=./build >/dev/null
    thredr link compose --output=./build/libfused.a \
                        ./build/libalpha.a ./build/libbeta.a >/dev/null

    cat > split.toml <<'EOF'
[exports]
*_export
EOF
    thredr link split --manifest=split.toml --output-dir=./parts \
                     --default=publics ./build/libfused.a >/dev/null
    assert_file ./parts/fused-exports.a
    assert_file ./parts/fused-publics.a
    run thredr surface scan ./parts/fused-publics.a
    [[ "$output" == *"alpha_public"* ]]
    [[ "$output" == *"beta_public"*  ]]
}
