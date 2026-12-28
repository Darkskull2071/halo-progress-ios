#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen is not installed."
  echo "Install it on your Mac with: brew install xcodegen"
  exit 1
fi

xcodegen generate
echo "Created HaloProgress.xcodeproj."
echo "Open it with: open HaloProgress.xcodeproj"
