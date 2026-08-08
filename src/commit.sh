#!/usr/bin/env bash
#
# Commit the regenerated client when the test suite fails. Unlike release.sh,
# this does NOT bump the version, tag or create a release — it only preserves
# the generated work on the triggering branch.
#
# Usage: commit.sh <token> <git-user> <git-email>
set -euo pipefail

TOKEN="${1:?token required}"
GIT_USER="${2:-nimbase-bot[bot]}"
GIT_EMAIL="${3:-nimbase-bot[bot]@users.noreply.github.com}"

cd "$GITHUB_WORKSPACE"

git config user.name "$GIT_USER"
git config user.email "$GIT_EMAIL"

# Safety net: nothing to commit.
if ! git status --porcelain | grep -q .; then
  echo ">> No changes detected; nothing to commit"
  exit 0
fi

BRANCH="${GITHUB_HEAD_REF:-${GITHUB_REF_NAME}}"
if [ -z "$BRANCH" ]; then
  echo "!! Could not determine branch (GITHUB_REF_NAME empty)" >&2
  exit 1
fi

AUTH_URL="https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git"

echo ">> Committing regenerated clients (tests failing)"
git add -A
git commit -m "chore: regenerate clients from OpenAPI spec (tests failing)"

echo ">> Pushing to ${BRANCH}"
git push "$AUTH_URL" "HEAD:${BRANCH}"
