#!/bin/zsh
# Prepares a published release for Sparkle and Homebrew, in local checkouts only.
#
# Usage: scripts/prepare-update.sh <zip> <gh-pages checkout> <tap checkout>
#   <zip>               dist/AppDeployX-<version>.zip from scripts/release.sh (with <zip>.sha256 next to it)
#   <gh-pages checkout> a checkout of this repository's gh-pages branch (holds appcast.xml)
#   <tap checkout>      a checkout of the homebrew-tap repository (holds Casks/appdeployx.rb)
#
# Run it only after the GitHub release v<version> is live: the script downloads the release
# asset and stops unless it matches <zip>.sha256, so the appcast and cask never point at a
# missing or different file.
#
# What it does:
#   1. Signs the zip with Sparkle's sign_update (EdDSA key read from the login keychain;
#      macOS may ask to allow keychain access) and verifies the signature.
#   2. Adds a new <item> at the top of <gh-pages>/appcast.xml, with
#      docs/release-notes/<version>.md embedded as markdown, and checks the XML.
#   3. Sets `version` and `sha256` in <tap>/Casks/appdeployx.rb and runs `brew style`
#      (and `brew audit` when that checkout is the tapped copy).
#   4. Prints both diffs. It never commits or pushes: publishing the appcast and the cask
#      needs the owner's approval each time.
#
# Optional environment variables:
#   SPARKLE_BIN    Sparkle tools folder (default: the one scripts/release.sh downloaded,
#                  build/release/SourcePackages/artifacts/sparkle/Sparkle/bin)
#   GITHUB_REPO    owner/name of this repository (default: g761007/AppDeployX)
#   TAP_NAME       Homebrew tap name (default: g761007/tap)
#   DOWNLOAD_BASE  release download base URL (default: https://github.com/$GITHUB_REPO/releases/download)

set -euo pipefail

(( $# == 3 )) || { print -u2 "Usage: $0 <zip> <gh-pages checkout> <tap checkout>"; exit 2; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="${1:A}"
PAGES="${2:A}"
TAP="${3:A}"
SPARKLE_BIN="${SPARKLE_BIN:-$ROOT/build/release/SourcePackages/artifacts/sparkle/Sparkle/bin}"
GITHUB_REPO="${GITHUB_REPO:-g761007/AppDeployX}"
TAP_NAME="${TAP_NAME:-g761007/tap}"
DOWNLOAD_BASE="${DOWNLOAD_BASE:-https://github.com/$GITHUB_REPO/releases/download}"
APPCAST="$PAGES/appcast.xml"
CASK="$TAP/Casks/appdeployx.rb"
KEY_PLACEHOLDER="REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY"

step() { print -P "%B==> $1%b"; }
fail() { print -u2 "ERROR: $1"; exit 1; }

[[ -f "$ZIP" ]] || fail "No zip at $ZIP"
[[ -f "$ZIP.sha256" ]] || fail "No checksum file at $ZIP.sha256"
[[ -x "$SPARKLE_BIN/sign_update" ]] || fail "sign_update not found in $SPARKLE_BIN (run scripts/release.sh first, or set SPARKLE_BIN)"
[[ -d "$PAGES" ]] || fail "No gh-pages checkout at $PAGES"
[[ -f "$CASK" ]] || fail "No cask at $CASK (copy packaging/homebrew/Casks/appdeployx.rb there first)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

step "Checking the zip"
SHA256=$(awk '{print $1}' "$ZIP.sha256")
[[ "$(shasum -a 256 "$ZIP" | awk '{print $1}')" == "$SHA256" ]] || fail "$ZIP does not match $ZIP.sha256"
ditto -x -k "$ZIP" "$TMP/app"
PLIST="$TMP/app/AppDeployX.app/Contents/Info.plist"
[[ -f "$PLIST" ]] || fail "The zip does not contain AppDeployX.app"
plist() { /usr/libexec/PlistBuddy -c "Print $1" "$PLIST"; }
VERSION=$(plist CFBundleShortVersionString)
BUILD=$(plist CFBundleVersion)
MIN_OS=$(plist LSMinimumSystemVersion)
APP_KEY=$(plist SUPublicEDKey 2>/dev/null || true)
[[ -n "$APP_KEY" && "$APP_KEY" != "$KEY_PLACEHOLDER" ]] || fail "The app in the zip has no real SUPublicEDKey."
[[ "$BUILD" == <-> ]] || fail "CFBundleVersion must be a whole number for Sparkle (got $BUILD)."
[[ "$(basename "$ZIP")" == "AppDeployX-$VERSION.zip" ]] || fail "Expected the zip to be named AppDeployX-$VERSION.zip"
print "AppDeployX $VERSION ($BUILD), minimum macOS $MIN_OS"

NOTES="$ROOT/docs/release-notes/$VERSION.md"
[[ -f "$NOTES" ]] || fail "No release notes at docs/release-notes/$VERSION.md"
grep -q ']]>' "$NOTES" && fail "The release notes contain ']]>', which cannot go in a CDATA section."

step "Checking the published release asset"
URL="$DOWNLOAD_BASE/v$VERSION/AppDeployX-$VERSION.zip"
curl -fsSL -o "$TMP/published.zip" "$URL" || fail "Could not download $URL (publish the GitHub release first)."
[[ "$(shasum -a 256 "$TMP/published.zip" | awk '{print $1}')" == "$SHA256" ]] || fail "The published asset does not match $ZIP.sha256"
print "Published asset matches: $URL"

step "Checking the appcast"
if [[ ! -f "$APPCAST" ]]; then
  cat > "$APPCAST" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>AppDeployX</title>
    <language>en</language>
  </channel>
</rss>
XML
  print "Created $APPCAST"
fi
xmllint --noout "$APPCAST"
LATEST=$(sed -n 's:.*<sparkle\:version>\([0-9][0-9]*\)</sparkle\:version>.*:\1:p' "$APPCAST" | sort -n | tail -1)
if [[ -n "$LATEST" ]] && (( BUILD <= LATEST )); then
  fail "CFBundleVersion $BUILD is not newer than the latest appcast item ($LATEST): Sparkle would not offer it."
fi

step "Signing the update (EdDSA key from the login keychain)"
SIGNATURE_ATTRS=$("$SPARKLE_BIN/sign_update" "$ZIP")
ED_SIGNATURE=$(print -r -- "$SIGNATURE_ATTRS" | sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p')
LENGTH=$(print -r -- "$SIGNATURE_ATTRS" | sed -n 's/.*length="\([0-9]*\)".*/\1/p')
[[ -n "$ED_SIGNATURE" && -n "$LENGTH" ]] || fail "Unexpected sign_update output: $SIGNATURE_ATTRS"
[[ "$LENGTH" == "$(stat -f %z "$ZIP")" ]] || fail "sign_update reported length $LENGTH, which is not the zip's size."
"$SPARKLE_BIN/sign_update" --verify "$ZIP" "$ED_SIGNATURE" || fail "The new signature does not verify."
print "Signature verified."

step "Adding the appcast item"
{
  print "    <item>"
  print "      <title>Version $VERSION</title>"
  print "      <pubDate>$(LC_ALL=C date -R)</pubDate>"
  print "      <sparkle:version>$BUILD</sparkle:version>"
  print "      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>"
  print "      <sparkle:minimumSystemVersion>$MIN_OS</sparkle:minimumSystemVersion>"
  print "      <sparkle:fullReleaseNotesLink>https://github.com/$GITHUB_REPO/releases</sparkle:fullReleaseNotesLink>"
  print -n "      <description sparkle:format=\"markdown\"><![CDATA["
  cat "$NOTES"
  print "]]></description>"
  print "      <enclosure url=\"$URL\" length=\"$LENGTH\" type=\"application/octet-stream\" sparkle:edSignature=\"$ED_SIGNATURE\"/>"
  print "    </item>"
} > "$TMP/item.xml"
# Newest first: insert before the first existing <item>, or before </channel> in an empty feed.
awk -v itemfile="$TMP/item.xml" '
  BEGIN { while ((getline line < itemfile) > 0) item = item line "\n" }
  !done && (/<item>/ || /<\/channel>/) { printf "%s", item; done = 1 }
  { print }
' "$APPCAST" > "$TMP/appcast.xml"
xmllint --noout "$TMP/appcast.xml"
cp "$TMP/appcast.xml" "$APPCAST"
print "Updated $APPCAST"

step "Updating the cask"
sed -i '' \
  -e "s/^  version \".*\"$/  version \"$VERSION\"/" \
  -e "s/^  sha256 \".*\"$/  sha256 \"$SHA256\"/" \
  "$CASK"
grep -q "^  version \"$VERSION\"$" "$CASK" && grep -q "^  sha256 \"$SHA256\"$" "$CASK" || fail "Could not set version and sha256 in $CASK"
brew style "$CASK"
TAPPED=$(brew --repository "$TAP_NAME" 2>/dev/null || true)
if [[ -n "$TAPPED" && "${TAPPED:A}" == "$TAP" ]]; then
  brew audit --cask --strict --online "$TAP_NAME/appdeployx"
else
  print -u2 "Skipped brew audit: $TAP is not the tapped copy of $TAP_NAME. Run: brew audit --cask --strict --online $TAP_NAME/appdeployx"
fi

step "Review (nothing was committed or pushed)"
git -C "$PAGES" --no-pager diff --stat 2>/dev/null || true
git -C "$PAGES" status --short 2>/dev/null || true
git -C "$TAP" --no-pager diff 2>/dev/null || true
print
print "After the GitHub release is live and the owner approves, publish in this order:"
print "  1. git -C \"$PAGES\" add appcast.xml && git -C \"$PAGES\" commit -m \"Release $VERSION\" && git -C \"$PAGES\" push"
print "  2. git -C \"$TAP\" add Casks/appdeployx.rb && git -C \"$TAP\" commit -m \"appdeployx $VERSION\" && git -C \"$TAP\" push"
