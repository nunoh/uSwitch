#!/bin/bash
# Prints the version of a beta built from HEAD, e.g. 0.9.0-beta.3.
# X.Y.Z is the next stable version, by the same rule as release-please before
# 1.0: a feature or a breaking change bumps the minor, anything else the patch.
# N counts the commits since the last stable tag, so it restarts with each release.
set -euo pipefail

last=$(git describe --tags --abbrev=0 --match 'v*')
IFS=. read -r major minor patch <<<"${last#v}"
log=$(git log --no-merges --format='%s%n%b' "$last..HEAD")

if grep -qE '^(feat(\([^)]*\))?|[a-z]+(\([^)]*\))?!): |^BREAKING CHANGE: ' <<<"$log"; then
  next="$major.$((minor + 1)).0"
else
  next="$major.$minor.$((patch + 1))"
fi
echo "$next-beta.$(git rev-list --count "$last..HEAD")"
