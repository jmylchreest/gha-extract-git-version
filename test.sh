#!/usr/bin/env bash
set -eu
here=$(pwd)
repo=$(mktemp -d)
trap 'rm -rf "$repo"' EXIT
cd "$repo"
git init -q -b main
git config user.name Test
git config user.email test@example.org
git config commit.gpgsign false
git config tag.gpgsign false
commit() { git commit -qm test --allow-empty; }
check() {
  local tag=$1 expected=$2 release=$3 pre=$4
  GITHUB_REF="$tag" GITHUB_OUTPUT="$repo/out" bash "$here/version.sh"
  for line in "arch_version=$expected" "is_release=$release" "is_prerelease=$pre"; do
    grep -Fxq "$line" out || { cat out; echo "Missing $line"; exit 1; }
  done
  echo "OK $tag $expected"
}
commit
check refs/heads/main 0.0.1dev1 false true
git tag v1.2.3
git tag v99.0.0
check refs/heads/main 1.2.3 false false
check refs/tags/v1.2.3 1.2.3 true false
commit
check refs/heads/main 1.2.4dev1 false true
git tag v1.2.4-rc.1
check refs/tags/v1.2.4-rc.1 1.2.4rc1 false true
git tag release/2.0.1
RELEASE_PATTERN='release/*' check refs/tags/release/2.0.1 2.0.1 true false
RELEASE_PATTERN='release/[0-9.]*' PATTERN_TYPE=regex check refs/tags/release/2.0.1 2.0.1 true false
check refs/tags/release/2.0.1 1.2.4dev1 false true
commit
check refs/heads/main 1.2.4dev2 false true
git tag v1.2.4-dev.2
check refs/tags/v1.2.4-dev.2 1.2.4dev2 false true
git tag vbad
if GITHUB_REF=refs/tags/vbad GITHUB_OUTPUT=out bash "$here/version.sh"; then exit 1; fi
if PATTERN_TYPE=regex RELEASE_PATTERN='[' GITHUB_OUTPUT=out bash "$here/version.sh"; then exit 1; fi
