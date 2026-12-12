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
#   SKIP_SPARKLE_KEY_CHECK=1  test builds only: skip comparing SUPublicEDKey with the
#                             public key of the Sparkle private key in the login keychain.
#                             Never set it for a build you publish.
#
# Usage: DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh
#
# The app embeds Sparkle.framework, which ships ad-hoc signed. Its nested parts are
# re-signed inside-out with the Developer ID (never with --deep), then the app itself.
# No entitlements are applied to the app: it is not sandboxed, and spawning
# `xcrun devicectl` and `ios-deploy` as child processes needs no hardened-runtime exception.
#
# The script only writes local files: it never pushes, tags or publishes.

set -euo pipefail

: "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION to your Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool keychain profile name}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/dist}"
WORK="$ROOT/build/release"
ARCHIVE="$WORK/AppDeployX.xcarchive"
APP="$WORK/AppDeployX.app"
SOURCE_PACKAGES="$WORK/SourcePackages"
SPARKLE_BIN="$SOURCE_PACKAGES/artifacts/sparkle/Sparkle/bin"
INFO_PLIST_SOURCE="$ROOT/Config/AppDeployX-Info.plist"
KEY_PLACEHOLDER="REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY"

step() { print -P "%B==> $1%b"; }
fail() { print -u2 "ERROR: $1"; exit 1; }

# Refuse before doing any work while the Sparkle public key is still the placeholder:
# a build without the real key could never install an update.
SOURCE_KEY=$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$INFO_PLIST_SOURCE" 2>/dev/null || true)
if [[ -z "$SOURCE_KEY" || "$SOURCE_KEY" == "$KEY_PLACEHOLDER" ]]; then
  fail "SUPublicEDKey in Config/AppDeployX-Info.plist is not set (still \"$KEY_PLACEHOLDER\"). Put the Sparkle public key there first (see README, Releasing)."
fi

rm -rf "$WORK"
mkdir -p "$WORK" "$OUTPUT_DIR"

step "Archiving (Release, unsigned)"
xcodebuild archive \
  -project "$ROOT/AppDeployX.xcodeproj" \
  -scheme AppDeployX \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" \
  -clonedSourcePackagesDirPath "$SOURCE_PACKAGES" \
  CODE_SIGNING_ALLOWED=NO \
  -quiet

ditto "$ARCHIVE/Products/Applications/AppDeployX.app" "$APP"

VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Contents/Info.plist")
ZIP="$OUTPUT_DIR/AppDeployX-$VERSION.zip"
step "Version $VERSION ($BUILD)"

step "Checking the Sparkle public key"
APP_KEY=$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$APP/Contents/Info.plist" 2>/dev/null || true)
[[ -n "$APP_KEY" && "$APP_KEY" != "$KEY_PLACEHOLDER" ]] || fail "The built app has no real SUPublicEDKey."
if [[ "${SKIP_SPARKLE_KEY_CHECK:-}" == "1" ]]; then
  print -u2 "WARNING: SKIP_SPARKLE_KEY_CHECK=1: SUPublicEDKey was not compared with the keychain. Do not publish this build."
else
  # Prints only the public key of the private key stored in the login keychain (no key is generated or exported).
  KEYCHAIN_KEY=$("$SPARKLE_BIN/generate_keys" -p) || fail "Could not read the Sparkle public key from the login keychain (generate_keys -p)."
  [[ "$KEYCHAIN_KEY" == "$APP_KEY" ]] || fail "SUPublicEDKey in the app does not match the Sparkle key in the login keychain."
  print "SUPublicEDKey matches the keychain key."
fi

step "Signing Sparkle inside-out with Developer ID + hardened runtime"
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
[[ -d "$SPARKLE" ]] || fail "Sparkle.framework is missing from the app."
sign() { codesign --force --timestamp --options runtime --sign "$DEVELOPER_ID_APPLICATION" "$@"; }
# Order matters: innermost code first, the framework after its contents, the app last.
sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
sign "$SPARKLE/Versions/B/Autoupdate"
sign "$SPARKLE/Versions/B/Updater.app"
sign "$SPARKLE"

step "Signing the app with Developer ID + hardened runtime"
sign "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

# Every nested part must carry the app's team, not the ad-hoc signature Sparkle ships with.
APP_TEAM=$(codesign -dv "$APP" 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ -n "$APP_TEAM" && "$APP_TEAM" != "not set" ]] || fail "The app has no team identifier."
for part in \
  "$SPARKLE/Versions/B/XPCServices/Installer.xpc" \
  "$SPARKLE/Versions/B/XPCServices/Downloader.xpc" \
  "$SPARKLE/Versions/B/Autoupdate" \
  "$SPARKLE/Versions/B/Updater.app" \
  "$SPARKLE"; do
  # Captured first: piping into `grep -q` would end codesign early, which fails under pipefail.
  PART_INFO=$(codesign -dv "$part" 2>&1)
  [[ "$PART_INFO" == *$'\n'"TeamIdentifier=$APP_TEAM"* ]] || fail "${part#$APP/} is not signed with the app's Developer ID."
  [[ "$PART_INFO" == *"(runtime)"* ]] || fail "${part#$APP/} has no hardened runtime."
done
print "Sparkle parts are signed with the app's team and hardened runtime."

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
print "Next: publish the GitHub release, then run scripts/prepare-update.sh (see README, Releasing)."
