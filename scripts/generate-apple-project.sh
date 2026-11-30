#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Install XcodeGen 2.48.0 to regenerate (brew install xcodegen). Opening and building the committed project does not need it." >&2
  exit 1
fi
expected="2.48.0"
actual="$(xcodegen --version | awk '{print $NF}')"
if [[ "$actual" != "$expected" ]]; then
  echo "Expected XcodeGen $expected, found $actual. Use the documented version to keep generation reproducible." >&2
  exit 1
fi
xcodegen generate --spec "$repo_root/Apple/project.yml" --project "$repo_root/Apple"
python3 "$repo_root/scripts/normalize-apple-project.py"
