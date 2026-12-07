bats_require_minimum_version 1.7.0

setup() {
    # GitHub Actions runs bash steps with -o pipefail
    set -o pipefail
    source "$BATS_TEST_DIRNAME/../funcs.sh"
    cat > "$BATS_TEST_TMPDIR/repositories.json" <<'EOF'
{
    "supportedModules": [
        {"github": "silverstripe/silverstripe-admin", "packagist": "silverstripe/admin", "majorVersionMapping": {"4": ["1"], "5": ["2"], "6": ["3"]}},
        {"github": "silverstripe/silverstripe-framework", "packagist": "silverstripe/framework", "majorVersionMapping": {"4": ["4"], "5": ["5"], "6": ["6"]}},
        {"github": "silverstripe/silverstripe-future", "packagist": "silverstripe/future", "majorVersionMapping": {"7": ["1"]}},
        {"github": "silverstripe/silverstripe-graphql", "packagist": "silverstripe/graphql", "majorVersionMapping": {"4": ["3", "4"], "5": ["5"], "6": ["6"]}}
    ],
    "misc": [
        {"github": "silverstripe/silverstripe-lorem", "packagist": "silverstripe/lorem", "majorVersionMapping": {"5": ["1"], "6": ["2"]}}
    ]
}
EOF
    MAP='{"1":"4","2":"5","3":"6"}'
}

tags_json() {
    local JSON="" TAG
    for TAG in "$@"; do
        JSON="$JSON{\"name\": \"$TAG\"},"
    done
    echo "[${JSON%,}]" > "$BATS_TEST_TMPDIR/tags.json"
}

# framework_highest_major

@test "framework_highest_major returns the highest CMS major for framework" {
    run framework_highest_major "$BATS_TEST_TMPDIR/repositories.json"
    [ "$status" -eq 0 ]
    [ "$output" = "6" ]
}

@test "framework_highest_major is empty when framework is missing" {
    echo '{"supportedModules": [{"github": "a/b", "packagist": "a/b", "majorVersionMapping": {"5": ["1"]}}], "misc": []}' > "$BATS_TEST_TMPDIR/repositories.json"
    run framework_highest_major "$BATS_TEST_TMPDIR/repositories.json"
    [ "$status" -eq 0 ]
    [ "$output" = "" ]
}

@test "framework_highest_major fails on invalid JSON" {
    echo 'not json' > "$BATS_TEST_TMPDIR/repositories.json"
    run framework_highest_major "$BATS_TEST_TMPDIR/repositories.json"
    [ "$status" -ne 0 ]
}

# framework_two_tag_exists

@test "framework_two_tag_exists returns 1 when the x.2.0 tag exists" {
    tags_json 6.2.1 6.2.0 6.1.0 5.4.0
    run framework_two_tag_exists 6 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
}

@test "framework_two_tag_exists returns 0 when only a x.2.0 pre-release exists" {
    tags_json 6.2.0-beta1 6.1.0 5.4.0
    run framework_two_tag_exists 6 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
}

@test "framework_two_tag_exists ignores x.2.0 tags for other majors" {
    tags_json 6.1.0 5.2.0
    run framework_two_tag_exists 6 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
}

@test "framework_two_tag_exists checks the major it is given" {
    tags_json 6.1.0 5.2.0
    run framework_two_tag_exists 5 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
}

@test "framework_two_tag_exists returns 0 when there are no tags" {
    tags_json
    run framework_two_tag_exists 6 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
}

@test "framework_two_tag_exists fails on invalid JSON" {
    echo 'not json' > "$BATS_TEST_TMPDIR/tags.json"
    run framework_two_tag_exists 6 "$BATS_TEST_TMPDIR/tags.json"
    [ "$status" -ne 0 ]
}

# module_map

@test "module_map maps module majors to CMS majors" {
    run module_map "$BATS_TEST_TMPDIR/repositories.json" silverstripe/silverstripe-admin
    [ "$status" -eq 0 ]
    [ "$output" = '{"1":"4","2":"5","3":"6"}' ]
}

@test "module_map does not include repositories in misc" {
    run module_map "$BATS_TEST_TMPDIR/repositories.json" silverstripe/silverstripe-lorem
    [ "$status" -eq 0 ]
    [ "$output" = "" ]
}

@test "module_map only maps the first module major for a CMS major" {
    run module_map "$BATS_TEST_TMPDIR/repositories.json" silverstripe/silverstripe-graphql
    [ "$status" -eq 0 ]
    [ "$output" = '{"3":"4","5":"5","6":"6"}' ]
}

@test "module_map is empty for an unknown repository" {
    run module_map "$BATS_TEST_TMPDIR/repositories.json" lorem/ipsum
    [ "$status" -eq 0 ]
    [ "$output" = "" ]
}

@test "module_map fails on invalid JSON" {
    echo 'not json' > "$BATS_TEST_TMPDIR/repositories.json"
    run module_map "$BATS_TEST_TMPDIR/repositories.json" silverstripe/silverstripe-admin
    [ "$status" -ne 0 ]
}

# should_dispatch

@test "should_dispatch dispatches a supported current major" {
    run --separate-stderr should_dispatch current "$MAP" 0 3 3.1
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
    [ "$stderr" = "" ]
}

@test "should_dispatch ignores the x.2.0 tag for the current major" {
    run --separate-stderr should_dispatch current "$MAP" 1 3 3
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
    [ "$stderr" = "" ]
}

@test "should_dispatch dispatches the previous major before the x.2.0 tag" {
    run --separate-stderr should_dispatch previous "$MAP" 0 2 2.4
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
    [ "$stderr" = "" ]
}

@test "should_dispatch does not dispatch the previous major after the x.2.0 tag" {
    run --separate-stderr should_dispatch previous "$MAP" 1 2 2.4
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
    [ "$stderr" = "Major 2 is no longer supported, CI will not be run" ]
}

@test "should_dispatch does not dispatch when there is no branch" {
    run --separate-stderr should_dispatch current "$MAP" 0 3 ""
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
    [ "$stderr" = "No appropriate branch found, CI will not be run" ]
}

@test "should_dispatch does not dispatch a repository without a module map" {
    run --separate-stderr should_dispatch current "" 0 3 3
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
    [ "$stderr" = "Major 3 is not supported, CI will not be run" ]
}

@test "should_dispatch fails when the major is missing from the module map" {
    # Pins the existing behaviour of the original inline step: jq fails on null | tonumber
    run should_dispatch current "$MAP" 0 9 9.0
    [ "$status" -ne 0 ]
}
