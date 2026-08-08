#!/usr/bin/env bash
#
# Install the Nimbase CLI from its git repository.
#
# Usage: bootstrap.sh <nimbase-ref>
#   <nimbase-ref>  git ref, e.g. "#head" or "#v0.2.0" (nimble URL fragment syntax)
set -euo pipefail

NIMBASE_REF="${1:-#head}"

echo ">> Installing Nimbase CLI (ref ${NIMBASE_REF})"
nimble install -y "https://github.com/nimbase/nimbase@${NIMBASE_REF}"

if ! command -v nimbase >/dev/null 2>&1; then
  echo "!! nimbase binary not found on PATH after install" >&2
  exit 1
fi

echo ">> nimbase $(nimbase --version 2>/dev/null || echo 'installed')"
