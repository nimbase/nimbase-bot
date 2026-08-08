#!/usr/bin/env bash
#
# Commit regenerated clients, tag the new version and create a GitHub release.
# Must only be invoked when the working tree actually changed (the action gates
# this on a prior diff check).
#
# Usage: release.sh <token> <next-version> <git-user> <git-email>
set -euo pipefail

TOKEN="${1:?token required}"
NEXT_VERSION="${2:?next-version required}"
GIT_USER="${3:-nimbase-bot[bot]}"
GIT_EMAIL="${4:-nimbase-bot[bot]@users.noreply.github.com}"

cd "$GITHUB_WORKSPACE"

# Ensure a valid identity for the bot commit (idempotent with action.yml).
git config user.name "$GIT_USER"
git config user.email "$GIT_EMAIL"

# Safety net: never tag/release without real changes.
if ! git status --porcelain | grep -q .; then
  echo ">> No changes detected; nothing to commit or release"
  exit 0
fi

TAG="v${NEXT_VERSION}"
BRANCH="${GITHUB_HEAD_REF:-${GITHUB_REF_NAME}}"
if [ -z "$BRANCH" ]; then
  echo "!! Could not determine branch (GITHUB_REF_NAME empty)" >&2
  exit 1
fi

AUTH_URL="https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git"

echo ">> Committing regenerated clients (version ${NEXT_VERSION})"
git add -A
git commit -m "chore: regenerate clients from OpenAPI spec (${NEXT_VERSION})"

echo ">> Pushing to ${BRANCH}"
git push "$AUTH_URL" "HEAD:${BRANCH}"

if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
  echo ">> Tag ${TAG} already exists; skipping tag push"
else
  echo ">> Tagging ${TAG}"
  git tag "$TAG"
  git push "$AUTH_URL" "refs/tags/${TAG}"
fi

echo ">> Authenticating gh"
echo "$TOKEN" | gh auth login --with-token

if gh release view "$TAG" >/dev/null 2>&1; then
  echo ">> Release ${TAG} already exists; skipping"
else
  echo ">> Creating release ${TAG}"
  gh release create "$TAG" --generate-notes --target "$BRANCH"
fi

echo ">> Released ${TAG}"
