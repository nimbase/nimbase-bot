#!/usr/bin/env bash
#
# Run the client test suite after regeneration. On failure, file a GitHub issue
# (or append the errors to an existing open one) and exit non-zero so the
# bot never commits/tags/releases broken code.
#
# Usage: test.sh <token> [test-command]
#   <token>         token for gh (bot PAT or GITHUB_TOKEN with issues: write)
#   <test-command>  command to run the test suite (default: nimble test)
set -euo pipefail

TOKEN="${1:-}"
TEST_CMD="${2:-nimble test}"
LABEL="nimbase-bot"
MAX_LOG_BYTES=30000

cd "$GITHUB_WORKSPACE"

GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-unknown/repo}"
GITHUB_SHA="${GITHUB_SHA:-unknown}"
GITHUB_RUN_ID="${GITHUB_RUN_ID:-0}"
GITHUB_SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
GITHUB_EVENT_NAME="${GITHUB_EVENT_NAME:-manual}"

if [ -n "$TOKEN" ]; then
  export GH_TOKEN="$TOKEN"
fi

LOG="$(mktemp)"
echo ">> Running: $TEST_CMD"

if ! bash -c "$TEST_CMD" >"$LOG" 2>&1; then
  echo "!! Tests failed; opening an issue" >&2

  gh label create "$LABEL" --repo "$GITHUB_REPOSITORY" \
    --color "d73a4a" --description "Issues opened by NimbaseBot" 2>/dev/null || true

  BODY="$(mktemp)"
  {
    echo "## :x: \`$TEST_CMD\` failed after client regeneration"
    echo
    echo "- **Repo:** \`$GITHUB_REPOSITORY\`"
    echo "- **Commit:** \`$GITHUB_SHA\`"
    echo "- **Run:** $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
    echo "- **Trigger:** \`$GITHUB_EVENT_NAME\`"
    echo
    echo "### Errors"
    echo '```'
    tail -c "$MAX_LOG_BYTES" "$LOG"
    echo '```'
    if [ "$(wc -c <"$LOG")" -gt "$MAX_LOG_BYTES" ]; then
      echo
      echo "_Log truncated to the last ${MAX_LOG_BYTES} bytes._"
    fi
  } >"$BODY"

  open_issue="$(
    gh issue list --repo "$GITHUB_REPOSITORY" --label "$LABEL" --state open \
      --limit 1 --json number --jq '.[0].number' 2>/dev/null || true
  )"

  if [ -n "$open_issue" ]; then
    echo ">> Appending errors to existing issue #${open_issue}"
    gh issue comment "$open_issue" --repo "$GITHUB_REPOSITORY" --body-file "$BODY"
  else
    echo ">> Creating new issue"
    gh issue create --repo "$GITHUB_REPOSITORY" \
      --title "Test failures after client regeneration" \
      --label "$LABEL" \
      --body-file "$BODY"
  fi

  rm -f "$BODY" "$LOG"
  exit 1
fi

echo ">> Tests passed"
rm -f "$LOG"
