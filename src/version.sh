#!/usr/bin/env bash
#
# Compute the next package version from existing git tags (starting at 0.1.0
# when there are none), write it into the repo-root *.nimble, and print it.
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

# Highest semver tag vX.Y.Z already released (version-sorted).
latest="$(
  git tag --list | sed -E 's/^v//' | \
  grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1 || true
)"

case "$BUMP" in
  patch|minor|major|none) ;;
  *)
    echo "!! Unknown bump level '$BUMP' (expected patch|minor|major|none)" >&2
    exit 1
    ;;
esac

# bump: none -> keep the last tag; no tags yet -> Nim packages start at 0.1.0.
if [ -z "$latest" ]; then
  new_version="0.1.0"
elif [ "$BUMP" = "none" ]; then
  new_version="$latest"
else
  IFS='.' read -r major minor patch <<<"$latest"
  case "$BUMP" in
    patch) patch=$((patch + 1)) ;;
    minor) minor=$((minor + 1)); patch=0 ;;
    major) major=$((major + 1)); minor=0; patch=0 ;;
  esac
  new_version="${major}.${minor}.${patch}"
fi

echo ">> next version: $new_version ($BUMP)" >&2

temp_file="$(mktemp)"
found=false
while IFS= read -r line; do
  if [[ "$line" =~ ^[[:space:]]*version[[:space:]]*=[[:space:]]*\" ]]; then
    line="${line%%\"*}\"${new_version}\"${line#*\"*\"}"
    found=true
  fi
  printf '%s\n' "$line"
done <"$NIMBLE" >"$temp_file"
mv "$temp_file" "$NIMBLE"

if [ "$found" = false ]; then
  echo "!! No 'version = \"x.y.z\"' line found in $NIMBLE" >&2
  exit 1
fi

echo "$new_version"
