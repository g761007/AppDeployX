#!/bin/zsh
# Builds a signed, notarized and stapled AppDeployX release zip.
#
# Required environment variables (never commit their values):
#   DEVELOPER_ID_APPLICATION  Developer ID Application identity: SHA-1 hash or full name,
#                             see `security find-identity -v -p codesigning`
#   NOTARY_PROFILE            notarytool keychain profile name
#                             (created once with `xcrun notarytool store-credentials`)
# Optional:
#   OUTPUT_DIR                where the zip goes (default: dist/, gitignored)
#
# Usage: DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh
#
# No entitlements are applied: the app is not sandboxed, and spawning `xcrun devicectl`
# and `ios-deploy` as child processes needs no hardened-runtime exception.

set -euo pipefail

: "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION to your Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool keychain profile name}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/dist}"
WORK="$ROOT/build/release"
ARCHIVE="$WORK/AppDeployX.xcarchive"
APP="$WORK/AppDeployX.app"

step() { print -P "%B==> $1%b"; }

rm -rf "$WORK"
mkdir -p "$WORK" "$OUTPUT_DIR"

step "Archiving (Release, unsigned)"
xcodebuild archive \
  -project "$ROOT/AppDeployX.xcodeproj" \
  -scheme AppDeployX \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" \
  CODE_SIGNING_ALLOWED=NO \
  -quiet

ditto "$ARCHIVE/Products/Applications/AppDeployX.app" "$APP"

VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Contents/Info.plist")
ZIP="$OUTPUT_DIR/AppDeployX-$VERSION.zip"
step "Version $VERSION ($BUILD)"

step "Signing with Developer ID + hardened runtime"
codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID_APPLICATION" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

step "Notarizing"
SUBMIT_ZIP="$WORK/AppDeployX-notarize.zip"
ditto -c -k --keepParent "$APP" "$SUBMIT_ZIP"
RESULT_JSON="$WORK/notarize.json"
xcrun notarytool submit "$SUBMIT_ZIP" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > "$RESULT_JSON"
STATUS=$(/usr/bin/plutil -extract status raw -o - "$RESULT_JSON")
SUBMISSION_ID=$(/usr/bin/plutil -extract id raw -o - "$RESULT_JSON")
print "Submission $SUBMISSION_ID: $STATUS"
if [[ "$STATUS" != "Accepted" ]]; then
  xcrun notarytool log "$SUBMISSION_ID" --keychain-profile "$NOTARY_PROFILE" || true
  print -u2 "Notarization failed with status: $STATUS"
  exit 1
fi

step "Stapling"
xcrun stapler staple "$APP"

step "Verifying"
codesign --verify --deep --strict --verbose=2 "$APP"
spctl -a -vv -t exec "$APP"
xcrun stapler validate "$APP"

step "Packaging"
rm -f "$ZIP" "$ZIP.sha256"
ditto -c -k --keepParent "$APP" "$ZIP"
(cd "$OUTPUT_DIR" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

print
print "Release zip: $ZIP"
cat "$ZIP.sha256"
