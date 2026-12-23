#!/usr/bin/env bash
# upload.sh <path/to/App.xcarchive> — signs the archive for the App Store (cloud-managed certificate) and uploads it to TestFlight.
set -euo pipefail
ARCHIVE="$1"
cat > "$RUNNER_TEMP/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>NVDSZ7L5MS</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$RUNNER_TEMP/ExportOptions.plist" \
  -exportPath "$RUNNER_TEMP/export" -allowProvisioningUpdates -authenticationKeyPath ~/private_keys/AuthKey_$ASC_KEY_ID.p8 \
  -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" > "$RUNNER_TEMP/export.log" 2>&1 \
  || { grep -iE "error|Validation|No suitable application" "$RUNNER_TEMP/export.log" | sort -u | head -40; tail -40 "$RUNNER_TEMP/export.log"; exit 1; }
tail -5 "$RUNNER_TEMP/export.log"
