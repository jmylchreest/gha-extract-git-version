# Extract Git Version Action

A GitHub composite action for extracting semantic version information from git tags using a gitversion-style approach.

## Features

- Parses version from git tags (e.g., `v1.2.3`)
- Computes dev versions for commits after a tag
- Provides both semver-compliant (`+`) and tag-compatible (`-`) version strings
- Exposes version components, state flags, and build metadata

## Usage

```yaml
- uses: actions/checkout@v4
  with:
    fetch-depth: 0  # Required for version detection

- uses: jmylchreest/gha-extract-git-version@v2
  id: version

- run: echo "Version: ${{ steps.version.outputs.version }}"
```

## Inputs

| Input | Description | Default |
|-------|-------------|---------|
| `prefix` | Tag prefix | `v` |
| `release-pattern` | Full tag name selector | prefix followed by `*` |
| `release-pattern-type` | Bash `glob` or extended `regex` | `glob` |
| `exclude` | Skip matching ancestor versions | `*-*` |

## Outputs

### Version Strings

| Output | Description | Example |
|--------|-------------|---------|
| `version` | Semver-compliant version (uses `+` for build metadata) | `1.2.3-dev.5+abc1234` |
| `version_tag` | Tag-compatible version (uses `-` instead of `+`) | `v1.2.3-dev.5` |
| `arch_version` | Arch pkgver | `1.2.3dev5` |
| `version_core` | Core version without prerelease/build metadata | `1.2.3` |

### Version Components

| Output | Description | Example |
|--------|-------------|---------|
| `major` | Major version number | `1` |
| `minor` | Minor version number | `2` |
| `patch` | Patch version number | `3` |
| `commits` | Commits since last tag | `5` |

### Previous/Next Versions

| Output | Description | Example |
|--------|-------------|---------|
| `last_version` | Last tagged version (without prefix) | `1.2.2` |
| `last_tag` | Last tag (with prefix) | `v1.2.2` |
| `next_version` | Next patch version (for dev builds) | `1.2.3` |

### State Flags

| Output | Description | Values |
|--------|-------------|--------|
| `is_tagged` | Current commit has a version tag | `true`/`false` |
| `is_release` | Stable tag ref at HEAD | `true`/`false` |
| `is_prerelease` | Version contains prerelease identifier | `true`/`false` |

### Build Metadata

| Output | Description | Example |
|--------|-------------|---------|
| `sha` | Short commit SHA (7 chars) | `abc1234` |
| `sha_full` | Full commit SHA | `abc1234...` |
| `date` | Build timestamp (ISO 8601 UTC) | `2024-01-15T10:30:00Z` |
| `dirty` | Working tree has uncommitted changes | `true`/`false` |

## Selecting releases in v2

GitHub evaluates workflow trigger globs before this action runs. It cannot
evaluate the action's regex. Use a sufficiently broad trigger and filter the
short tag name in the action. Both modes match the whole string.

```yaml
on:
  push:
    tags: ['**']
jobs:
  version:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: jmylchreest/gha-extract-git-version@v2
        id: version
        with:
          prefix: 'release/'
          release-pattern: 'release/[0-9]+[.][0-9]+[.][0-9]+(-.*)?'
          release-pattern-type: regex
```

A matching tag must carry a SemVer after the prefix. Set prefix explicitly
when it contains digits. Invalid selected versions fail the action.
`matched_tag` includes explicit prereleases. In v2 only a stable tag ref at
HEAD sets `is_release=true`. A tag like v1.2.3-rc.1 sets is_prerelease
and produces 1.2.3rc1. Only publish stable Arch packages from stable tags.
The compact Arch suffix is designed for dev.N and rc.N. Arbitrary SemVer
suffixes can collide or sort differently in pacman.

Branch builds at an exact stable tag reuse its version without authorising
publication. Otherwise the nearest stable tag supplies the next patch and
distance. Before the first release use 0.0.1 and the full commit count.
The lowest stable version wins ties on a commit. Development GitHub tags
omit the SHA. The version output retains it as build metadata.

## Local builds

The action ships the same [standalone helper](https://github.com/jmylchreest/gha/blob/02e753e54d6c8b2fce4905083af46950d1a94aaf/git-version.sh)
that PKGBUILDs and Justfiles can pin directly. CI checks that the local
copy matches that revision. The action needs no network access to load it.

```bash
bash git-version.sh --format semver
bash git-version.sh --format tag
source ./git-version.sh
arch_pkgver ./checkout
```

Update git-version.sh and the workflow pin together when adopting a new helper.
