#!/bin/zsh -f
# Run after a tested DMG build on the release Mac. Nothing is uploaded.
set -euo pipefail
cd "${0:A:h}/.."
v=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
name="GameBridge-$v-arm64.dmg"
tools="$PWD/build/Sparkle/bin"
account=local.gamebridge.launcher.updates
pub=$(plutil -extract SUPublicEDKey raw Info.plist)
[[ "$("$tools/generate_keys" --account "$account" -p)" == "$pub" ]] || { print -u2 'GameBridge signing key unavailable.'; exit 1; }
cd "build/Release/v$v"
shasum -a 256 -c SHA256SUMS
sig=$("$tools/sign_update" --account "$account" -p "$name")
"$tools/sign_update" --account "$account" --verify "$name" "$sig"
cat > ready.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel>
<title>GameBridge</title>
<sparkle:bundleIdentifier>local.gamebridge.launcher</sparkle:bundleIdentifier>
<item>
<title>GameBridge $v</title>
<sparkle:version>$build</sparkle:version>
<sparkle:shortVersionString>$v</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
<enclosure url="https://github.com/somonox/GameBridge/releases/download/v$v/$name" length="$(stat -f '%z' "$name")" type="application/octet-stream" sparkle:edSignature="$sig"/>
</item>
</channel></rss>
EOF
"$tools/sign_update" --account "$account" ready.xml
"$tools/sign_update" --account "$account" --verify ready.xml
mv ready.xml appcast.xml
