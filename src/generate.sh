#!/usr/bin/env bash
#
# Regenerate the client(s) in the checked-out repo.
#
# Usage: generate.sh <gen-command> <specs-dir> <output-dir> <config>
#   gen-command  if non-empty, run this verbatim from the repo root and skip
#                the default loop below.
#   specs-dir    default loop: directory of OpenAPI spec files.
#   output-dir   default loop: destination for generated clients.
#   config       optional nimbase.oapi.config.yaml passed to `nimbase oapi.gen`.
#
# Regeneration only ever replaces the generated `src/` and `tests/` directories;
# every other file in the repo (README, *.nimble, workflows, LICENSE, examples,
# postscripts/prescripts/scripts, ...) is left untouched. Each client is
# generated into a temporary directory and its `src`/`tests` are copied over,
# so a full-package wipe (`removeDir` on the output dir) can never happen.
set -euo pipefail

GEN_COMMAND="${1:-}"
SPECS_DIR="${2:-specs}"
OUTPUT_DIR="${3:-.}"
CONFIG="${4:-}"

cd "$GITHUB_WORKSPACE"

if [ -n "$GEN_COMMAND" ]; then
  echo ">> Running gen-command: $GEN_COMMAND"
  eval "$GEN_COMMAND"
  exit 0
fi

if [ ! -d "$SPECS_DIR" ]; then
  echo "!! No gen-command provided and specs-dir '$SPECS_DIR' does not exist" >&2
  echo "   Set the 'gen-command' action input (e.g. scripts/gen.sh) or create $SPECS_DIR" >&2
  exit 1
fi

shopt -s nullglob
specs=("$SPECS_DIR"/*.json "$SPECS_DIR"/*.yaml "$SPECS_DIR"/*.yml)
shopt -u nullglob

if [ "${#specs[@]}" -eq 0 ]; then
  echo "!! No .json/.yaml/.yml specs found in '$SPECS_DIR'" >&2
  exit 1
fi

config_args=()
if [ -n "$CONFIG" ]; then
  config_args=(--config:"$CONFIG")
fi

mkdir -p "$OUTPUT_DIR"

for spec in "${specs[@]}"; do
  name="$(basename "$spec")"
  name="${name%.json}"
  name="${name%.yaml}"
  name="${name%.yml}"
  echo ">> Generating $name from $spec"
  tmp="$(mktemp -d)"
  nimbase oapi.gen "$spec" "$tmp/$name" -y "${config_args[@]}"
  rm -rf "$OUTPUT_DIR/src" "$OUTPUT_DIR/tests"
  cp -R "$tmp/$name/src" "$OUTPUT_DIR/"
  cp -R "$tmp/$name/tests" "$OUTPUT_DIR/"
  rm -rf "$tmp"
done

echo ">> Done regenerating ${#specs[@]} spec(s)"
