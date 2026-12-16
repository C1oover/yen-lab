#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
cases=$(nix-instantiate --eval --strict --json --expr 'builtins.mapAttrs (_: x: x.message) (import ./tests/errors.nix)')
jq -e 'length > 0' <<<"$cases" >/dev/null
for name in $(jq -er 'keys[]' <<<"$cases"); do
  expected=$(jq -er --arg name "$name" '.[$name]' <<<"$cases")
  if error=$(nix-instantiate --eval --strict --json tests/errors.nix -A "$name.result" 2>&1); then
    echo "$name unexpectedly succeeded" >&2
    exit 1
  fi
  grep -F "resources: $expected" <<<"$error"
done
