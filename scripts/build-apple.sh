#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
platform="${1:-all}"
configuration="${CONFIGURATION:-Debug}"
case "$platform" in
  all)
    "$0" macos
    "$0" ios
    exit 0
    ;;
  macos) scheme="LockIn-macOS"; destination="generic/platform=macOS" ;;
  ios) scheme="LockIn-iOS"; destination="generic/platform=iOS Simulator" ;;
  *) echo "Usage: $0 [macos|ios|all]" >&2; exit 2 ;;
esac
mkdir -p "$repo_root/artifacts/apple"
xcodebuild \
  -project "$repo_root/Apple/LockIn.xcodeproj" \
  -scheme "$scheme" \
  -configuration "$configuration" \
  -destination "$destination" \
  -derivedDataPath "$repo_root/DerivedData/apple-$platform" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build 2>&1 | tee "$repo_root/artifacts/apple/$platform-build.log"
