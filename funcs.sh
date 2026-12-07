# Dispatch CI support logic used by action.yml - sourced rather than executed
# Requires jq

# Prints the highest CMS major that silverstripe/framework is mapped to in repositories.json
# $1 - path to repositories.json
framework_highest_major() {
    jq -r '.supportedModules[] | select(.packagist == "silverstripe/framework") | .majorVersionMapping | keys[]' "$1" | tail -n 1
}

# Prints 1 if framework has a <major>.2.0 tag, otherwise 0
# $1 - framework major e.g. 6
# $2 - path to a JSON array of tags from the GitHub API
framework_two_tag_exists() {
    local FRAMEWORK_HIGHEST_MAJOR=$1
    local FRAMEWORK_TWO_TAG_EXISTS
    local TWO_TAG
    # Check if there is y.2.0 tag for the current supported major version of framework
    FRAMEWORK_TWO_TAG_EXISTS=0
    TWO_TAG=$(jq -r --arg framework_highest_major "$FRAMEWORK_HIGHEST_MAJOR" '.[] | select(.name == $framework_highest_major + ".2.0")' "$2") || return
    if [[ $TWO_TAG != "" ]]; then
      FRAMEWORK_TWO_TAG_EXISTS=1
    fi
    echo "$FRAMEWORK_TWO_TAG_EXISTS"
}

# Prints the module map as compact JSON
# $1 - path to repositories.json
# $2 - github repository e.g. silverstripe/silverstripe-admin
module_map() {
    local GITHUB_REPOSITORY=$2
    # Create a module map of { module_major: cms_version }
    # e.g. for silverstripe/admin it will be { "1": "4", "2": "5", "3": "6" }
    jq -r -c --arg github_repository "$GITHUB_REPOSITORY" '.supportedModules[] | select(.github == $github_repository) | .majorVersionMapping | to_entries | map({key: .value[0], value: .key}) | from_entries' "$1"
}

# Prints 1 if CI should be dispatched, otherwise 0 with the reason to stderr
# $1 - major type e.g. current
# $2 - module map from module_map()
# $3 - 1 or 0 from framework_two_tag_exists()
# $4 - major branch e.g. 3
# $5 - branch e.g. 3.1
should_dispatch() {
    local MAJOR_TYPE=$1
    local MODULE_MAP=$2
    local FRAMEWORK_TWO_TAG_EXISTS=$3
    local MAJOR_BRANCH=$4
    local BRANCH=$5
    local SHOULD_DISPATCH
    local CMS_VERSION
    SHOULD_DISPATCH=1
    if [[ $BRANCH == "" ]]; then
      echo "No appropriate branch found, CI will not be run" >&2
      SHOULD_DISPATCH=0
    fi
    CMS_VERSION=$(echo "$MODULE_MAP" | jq --arg major_branch "$MAJOR_BRANCH" '.[$major_branch] | tonumber') || return
    if [[ $CMS_VERSION == "" ]]; then
      echo "Major $MAJOR_BRANCH is not supported, CI will not be run" >&2
      SHOULD_DISPATCH=0
    fi
    if [[ $FRAMEWORK_TWO_TAG_EXISTS == "1" ]] && [[ $MAJOR_TYPE == "previous" ]]; then
      echo "Major $MAJOR_BRANCH is no longer supported, CI will not be run" >&2
      SHOULD_DISPATCH=0
    fi
    echo "$SHOULD_DISPATCH"
}
