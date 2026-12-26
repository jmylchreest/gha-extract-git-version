#!/usr/bin/env bash
# Source this file or execute it directly. Loading it never changes shell options.
resolve_version() {
  local selector=$1 kind=$2 exclude=$3 ref=$4 prefix=$5
  local tag core suffix named desc base commit hash
  local number='(0|[1-9][0-9]*)'
  local ident='(0|[1-9][0-9]*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*)'
  local meta='[0-9A-Za-z-]+'
  local semver="^(${number}\\.${number}\\.${number})(-${ident}(\\.${ident})*)?(\\+${meta}(\\.${meta})*)?$"
  local -a stable=()
  local entry
  [[ $(git rev-parse --is-shallow-repository) == false ]] || { echo "Fetch full history and tags" >&2; return 1; }
  case "$kind" in
    glob) ;;
    regex) [[ '' =~ ^($selector)$ ]] || [[ $? == 1 ]] || { echo "Invalid release regex" >&2; return 1; } ;;
    *) echo "Expected glob or regex" >&2; return 1 ;;
  esac
  matched_tag=false is_release=false is_prerelease=false is_tagged=false
  last_tag='' last_version='' commits=0
  local explicit='' explicit_tag=''
  while IFS= read -r tag; do
    if [[ $kind == glob ]]; then
      [[ $tag == $selector ]] || continue
    else
      [[ $tag =~ ^($selector)$ ]] || continue
    fi
    named=${tag#"$prefix"}
    if [[ $named == "$tag" && $tag =~ ^[^0-9]*(.*)$ ]]; then named=${BASH_REMATCH[1]}; fi
    if [[ ! $named =~ $semver ]]; then
      if [[ $ref == "refs/tags/$tag" ]]; then echo "Invalid version tag $tag" >&2; return 1; fi
      continue
    fi
    core=${BASH_REMATCH[1]}
    if [[ $ref == "refs/tags/$tag" ]]; then
      [[ $(git rev-parse "refs/tags/$tag^{commit}") == "$(git rev-parse HEAD)" ]] || return 1
      matched_tag=true explicit=$named explicit_tag=$tag
    fi
    [[ $named == "$core" ]] || continue
    [[ -z $exclude || ${named} != $exclude ]] || continue
    stable+=("--match=$tag")
  done < <(git tag --list)
  if [[ -n ${stable[0]-} ]]; then
    desc=$(git describe --tags --long "${stable[@]}" HEAD 2>/dev/null || :)
    if [[ $desc =~ ^(.+)-([0-9]+)-g[0-9a-f]+$ ]]; then
      base=${BASH_REMATCH[1]} commits=${BASH_REMATCH[2]}
      commit=$(git rev-parse "refs/tags/$base^{commit}") || return 1
      while IFS= read -r tag; do
        # Avoid associative arrays so the helper also runs on macOS Bash 3.2.
        for entry in "${stable[@]}"; do
          [[ $entry == "--match=$tag" ]] || continue
          last_tag=$tag
          last_version=${tag#"$prefix"}
          if [[ $last_version == "$tag" && $tag =~ ^[^0-9]*(.*)$ ]]; then last_version=${BASH_REMATCH[1]}; fi
          break 2
        done
      done < <(git tag --points-at "$commit" --sort=version:refname)
    fi
  fi
  hash=$(git rev-parse --short=7 HEAD) || return 1
  if [[ -z $last_version ]]; then
    commits=$(git rev-list --count HEAD) || return 1
    next_version=0.0.1
  else
    next_version=${last_version%.*}.$(( ${last_version##*.} + 1 ))
    if (( commits == 0 )); then is_tagged=true; fi
  fi
  if [[ -n $explicit ]]; then
    version=$explicit version_tag=$explicit_tag is_tagged=true commits=0
    version_core=${version%%[-+]*}
    if [[ ${version%%+*} == *-* ]]; then
      is_prerelease=true
    else
      is_release=true last_tag=$explicit_tag last_version=$explicit
      next_version=${version_core%.*}.$(( ${version_core##*.} + 1 ))
    fi
  elif [[ $is_tagged == true ]]; then
    version=$last_version version_tag=$last_tag version_core=$version
  else
    version_core=$next_version is_prerelease=true
    version_tag="${prefix}${next_version}-dev.${commits}"
    version="${next_version}-dev.${commits}+$hash"
  fi
  arch_version=${version%%+*}
  if [[ $arch_version == *-* ]]; then
    suffix=${arch_version#*-}
    arch_version="${version_core}${suffix//[.-]/}"
  fi
}

# Keep resolver outputs and directory changes private to each invocation.
git_version() (
  local format=semver prefix=v repo=. pattern='' kind=glob exclude='*-*' ref=''
  while (( $# )); do
    case $1 in
      --help|-h)
        echo 'git-version.sh [--format semver|tag|core|arch] [--prefix PREFIX] [--glob GLOB|--regex ERE] [--exclude GLOB] [--ref TAG] [DIR]'
        return 0 ;;
      --format|--prefix|--glob|--regex|--exclude|--ref)
        (( $# >= 2 )) || { echo "Missing value for $1" >&2; return 2; }
        case $1 in
          --format) format=$2 ;;
          --prefix) prefix=$2 ;;
          --glob) pattern=$2 kind=glob ;;
          --regex) pattern=$2 kind=regex ;;
          --exclude) exclude=$2 ;;
          --ref) ref="refs/tags/$2" ;;
        esac
        shift 2 ;;
      -*) echo "Unknown option: $1" >&2; return 2 ;;
      *) repo=$1; shift; (( $# == 0 )) || { echo 'Specify the directory last' >&2; return 2; } ;;
    esac
  done
  CDPATH='' cd -- "$repo" || return 1
  resolve_version "${pattern:-$prefix*}" "$kind" "$exclude" "$ref" "$prefix" || return 1
  if [[ -n $ref && $matched_tag != true ]]; then
    echo "No matching release tag at HEAD: $ref" >&2
    return 1
  fi
  case $format in
    semver) printf '%s\n' "$version" ;;
    tag) printf '%s\n' "$version_tag" ;;
    core) printf '%s\n' "$version_core" ;;
    arch) printf '%s\n' "$arch_version" ;;
    *) echo "Unknown version format: $format" >&2; return 2 ;;
  esac
)

arch_pkgver() { git_version --format arch "$@"; }

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  git_version "$@"
fi
