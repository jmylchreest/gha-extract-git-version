#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/git-version.sh"
prefix=${PREFIX-v}
resolve_version "${RELEASE_PATTERN:-$prefix*}" "${PATTERN_TYPE:-glob}" "${EXCLUDE-*-*}" "${GITHUB_REF:-}" "$prefix"
IFS=. read -r major minor patch <<< "$version_core"
sha_full=$(git rev-parse HEAD)
sha=$(git rev-parse --short=7 HEAD)
date=$(date -u +%FT%TZ)
dirty=false
git diff --quiet HEAD || dirty=true
for key in major minor patch commits sha sha_full version version_tag version_core last_version last_tag next_version is_tagged is_release is_prerelease date dirty matched_tag arch_version; do
  [[ ${!key} != *$'\n'* && ${!key} != *$'\r'* ]] || exit 1
  printf '%s=%s\n' "$key" "${!key}"
done > "$GITHUB_OUTPUT"
