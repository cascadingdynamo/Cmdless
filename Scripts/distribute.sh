#!/bin/bash
# Explicit distribution build only. Never use an ad-hoc fallback for public releases.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${DEVELOPER_ID:?Set DEVELOPER_ID to the full Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to the notarytool Keychain profile name}"
case "$DEVELOPER_ID" in
    "Developer ID Application: "*) ;;
    *) echo "A Developer ID Application certificate is required." >&2; exit 2 ;;
esac
if [ "$#" != 1 ]; then
    echo "Pass the previous signed Cmdless.app or --first-signed-release." >&2
    exit 2
fi
if [ "$1" != --first-signed-release ]; then codesign --verify --strict "$1"; fi
mkdir -p build/distribution
work=$(mktemp -d build/distribution/work.XXXXXXXX)
OUTPUT_DIR="$work" SKIP_ZIP=1 Scripts/build.sh
app="$work/Cmdless.app"
codesign --force --sign "$DEVELOPER_ID" --timestamp --options runtime "$app"
codesign --verify --strict "$app"
codesign -dvv "$app" 2>&1 | grep '^Authority=Developer ID Application: '
if [ "$1" != --first-signed-release ]; then Scripts/check-signing.sh "$1" "$app"; fi
ditto --norsrc -c -k --keepParent "$app" "$work/submission.zip"
xcrun notarytool submit "$work/submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
codesign --verify --strict "$app"
spctl --assess --type execute "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
preview=$(plutil -extract CmdlessPreview raw "$app/Contents/Info.plist" 2>/dev/null || true)
if [[ "$preview" =~ ^[0-9]+$ ]]; then version="$version-preview.$preview"; fi
out="build/distribution/Cmdless-$version-$(uname -m).zip"
ditto --norsrc -c -k --keepParent "$app" "$out"
unzip -tq "$out"
shasum -a 256 "$out"
