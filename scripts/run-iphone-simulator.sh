#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
"$repo_root/scripts/build-apple.sh" ios
device_id="$(python3 -c '
import json, os, subprocess, sys
try:
    result = subprocess.run(["xcrun", "simctl", "list", "devices", "available", "--json"], capture_output=True, text=True, check=True, timeout=60)
    devices = [d for runtime, group in json.loads(result.stdout)["devices"].items() if ".iOS-" in runtime for d in group if d.get("isAvailable") and d["name"].startswith("iPhone")]
    requested = os.environ.get("SIMULATOR_UDID")
    candidates = [d for d in devices if not requested or d["udid"] == requested]
    candidates.sort(key=lambda d: (d["state"] != "Booted", d["name"], d["udid"]))
    if not candidates:
        sys.exit("No available iPhone simulator found. Install an iOS runtime in Xcode Settings > Components, or check SIMULATOR_UDID.")
    print(candidates[0]["udid"])
except (subprocess.SubprocessError, ValueError, KeyError) as error:
    sys.exit("Simulator discovery failed; finish Xcode first-launch setup and retry: " + str(error))
')"
# boot returns an error for an already booted device; bootstatus below verifies readiness.
xcrun simctl boot "$device_id" 2>/dev/null || true
xcrun simctl bootstatus "$device_id" -b
open -a Simulator
app="$repo_root/DerivedData/apple-ios/Build/Products/${CONFIGURATION:-Debug}-iphonesimulator/LockIn.app"
xcrun simctl install "$device_id" "$app"
xcrun simctl launch "$device_id" org.lockin.app.ios
echo "Launched Lock In on simulator $device_id"
