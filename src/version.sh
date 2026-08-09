#!/usr/bin/env bash
#
# Bump the version in the repo-root *.nimble file and print the new version.
#
# Usage: version.sh <patch|minor|major|none>
set -euo pipefail

BUMP="${1:-patch}"

cd "$GITHUB_WORKSPACE"

# The repo must have exactly one *.nimble at the root (nested packages are
# excluded via find -maxdepth 1).
mapfile -t nimble_files < <(find . -maxdepth 1 -name '*.nimble' -print)
if [ "${#nimble_files[@]}" -eq 0 ]; then
  echo "!! No *.nimble found at repo root" >&2
  exit 1
fi
if [ "${#nimble_files[@]}" -gt 1 ]; then
  echo "!! Multiple *.nimble files at repo root; only one is supported:" >&2
  printf '   %s\n' "${nimble_files[@]}" >&2
  exit 1
fi

NIMBLE="${nimble_files[0]}"

version_line="$(grep -nE '^[[:space:]]*version[[:space:]]*=' "$NIMBLE" | head -1 || true)"
if [ -z "$version_line" ]; then
  echo "!! No 'version = \"x.y.z\"' line found in $NIMBLE" >&2
  exit 1
fi

current="$(sed -nE 's/^.*version[[:space:]]*=[[:space:]]*"([^"]+)".*$/\1/p' <<<"$version_line")"
if [ -z "$current" ]; then
  echo "!! Could not parse version from: $version_line" >&2
  exit 1
fi

IFS='.' read -r major minor patch <<<"$current"
major="${major:-0}"
minor="${minor:-0}"
patch="${patch:-0}"

case "$BUMP" in
  patch) patch=$((patch + 1)) ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  major) major=$((major + 1)); minor=0; patch=0 ;;
  none)  ;;
  *)
    echo "!! Unknown bump level '$BUMP' (expected patch|minor|major|none)" >&2
    exit 1
    ;;
esac

new_version="${major}.${minor}.${patch}"
echo ">> $current -> $new_version ($BUMP)" >&2

if [ "$current" != "$new_version" ]; then
  temp_file="$(mktemp)"
  while IFS= read -r line; do
    if [[ "$line" =~ ^[[:space:]]*version[[:space:]]*=[[:space:]]*\" ]]; then
      # keep everything before the opening quote and after the closing quote,
      # swap the quoted version for the bumped one.
      line="${line%%\"*}\"${new_version}\"${line#*\"*\"}"
    fi
    printf '%s\n' "$line"
  done <"$NIMBLE" >"$temp_file"
  mv "$temp_file" "$NIMBLE"
fi

echo "$new_version"
