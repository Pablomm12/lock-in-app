#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
platform="${1:-all}"
configuration="${CONFIGURATION:-Debug}"
platform_options=()
case "$platform" in
  all)
    "$0" macos
    "$0" ios
    exit 0
    ;;
  macos) scheme="LockIn-macOS"; destination="generic/platform=macOS" ;;
  ios) scheme="LockIn-iOS"; destination="generic/platform=iOS Simulator" ;;
  ios-device)
    scheme="LockIn-iOS"; destination="generic/platform=iOS"
    platform_options=(-sdk iphoneos -destination-timeout 30)
    ;;
  -h|--help)
    echo "Usage: $0 [macos|ios|ios-device|all]"
    echo "Unsigned builds: ios is Simulator; ios-device is physical iOS; all is macos + ios."
    echo "CONFIGURATION defaults to Debug. No signing, installation or device changes."
    exit 0
    ;;
  *) echo "Usage: $0 [macos|ios|ios-device|all]" >&2; exit 2 ;;
esac
mkdir -p "$repo_root/artifacts/apple"
# Conditional array expansion keeps empty options safe with Bash 3.2 and nounset.
xcodebuild \
  -project "$repo_root/Apple/LockIn.xcodeproj" \
  -scheme "$scheme" \
  -configuration "$configuration" \
  -destination "$destination" \
  ${platform_options[@]+"${platform_options[@]}"} \
  -derivedDataPath "$repo_root/DerivedData/apple-$platform" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build 2>&1 | tee "$repo_root/artifacts/apple/$platform-build.log"
