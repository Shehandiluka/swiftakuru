#!/usr/bin/env bash
# setup.sh — picks Xcode 26+ and writes the App Store Connect key for xcodebuild.
set -euo pipefail
X=$(ls -d /Applications/Xcode_2[6-9]*.app 2>/dev/null | grep -viE 'beta|candidate' | sort -V | tail -1)
[ -z "$X" ] && X=$(ls -d /Applications/Xcode_2[6-9]*.app | sort -V | tail -1)
echo "Using $X"; sudo xcode-select -s "$X"; xcodebuild -version
mkdir -p ~/private_keys
printf '%s\n' "$ASC_KEY_P8" > ~/private_keys/AuthKey_$ASC_KEY_ID.p8
