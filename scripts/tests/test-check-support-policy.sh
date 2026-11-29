#!/usr/bin/env bash
# Tests scripts/check-support-policy on the repository and on temporary copies with one source changed.
# Usage: scripts/tests/test-check-support-policy.sh (needs python3). Run by the "Support policy" job of test.yml.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
script="$repo/scripts/check-support-policy"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
files=(support.json Package.swift Sources/Shared/SwiftVersion.swift .github/workflows/test.yml
  .github/workflows/bottle.yml README.md docs/getting-started.md docs/ci.md docs/troubleshooting.md)

copy() {
  local f
  rm -rf "$work/repo"
  for f in "${files[@]}"; do
    mkdir -p "$work/repo/$(dirname "$f")"
    cp "$repo/$f" "$work/repo/$f"
  done
}

expect() {
  local name=$1 expected=$2 status=0
  "$script" "$work/repo" >"$work/out" 2>&1 || status=$?
  if [[ $status == "$expected" ]]; then
    echo "ok - $name"
  else
    echo "not ok - $name (exit $status, expected $expected)"
    cat "$work/out"
    failures=$((failures + 1))
  fi
}

mutate() {
  local name=$1 file=$2 from=$3 to=$4
  copy
  python3 - "$work/repo/$file" "$from" "$to" <<'PY'
import sys
path, old, new = sys.argv[1:]
text = open(path).read()
assert old in text, f"{old!r} not in {path}"
open(path, "w").write(text.replace(old, new, 1))
PY
  expect "$name" 1
}

copy
expect "the repository agrees with support.json" 0
mutate "minimum Swift changed in code only" Sources/Shared/SwiftVersion.swift '"6.1.2"' '"6.2"'
mutate "minimum Swift changed in support.json only" support.json '"6.1.2"' '"6.2"'
mutate "swift-tools-version changed" Package.swift 'swift-tools-version:6.0' 'swift-tools-version:6.1'
mutate "macOS platform changed" Package.swift '.macOS(.v15)' '.macOS(.v14)'
mutate "Xcode changed in test.yml" .github/workflows/test.yml 'Xcode_27.2.app' 'Xcode_27.3.app'
mutate "Linux container changed" .github/workflows/test.yml 'swift:6.1-noble' 'swift:6.2-noble'
mutate "bottle tag removed" .github/workflows/bottle.yml 'arm64_golden_gate arm64_tahoe arm64_sequoia' 'arm64_golden_gate arm64_tahoe'
mutate "README requirements changed" README.md 'Swift 6.1.2 or later' 'Swift 6.1 or later'
mutate "ci.md container changed" docs/ci.md '`container: swift:6.4-noble`' '`container: swift:6.3-noble`'
mutate "troubleshooting toolchain changed" docs/troubleshooting.md 'Verified on Swift 6.4' 'Verified on Swift 6.3'

exit $((failures > 0))
