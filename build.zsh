#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
app="$PWD/build/GameBridge.app"
bin="$app/Contents/MacOS"
res="$app/Contents/Resources"
icons="$PWD/build/GameBridge.iconset"
mkdir -p "$bin" "$res" "$icons"
cp Info.plist "$app/Contents/"
for size in 16 32 128 256 512; do
  rsvg-convert -w $size Art/Icon.svg -o "$icons/icon_${size}x${size}.png"
  rsvg-convert -w $((size * 2)) Art/Icon.svg -o "$icons/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$icons" -o "$res/GameBridge.icns"
rsvg-convert -w 144 Art/Icon.svg -o "$res/Brand.png"
for name in Peak Repo; do
  rsvg-convert "Art/$name.svg" -o "$res/$name.png"
done
swiftc -target arm64-apple-macos14.6 -O -whole-module-optimization Sources/*.swift -o "$bin/GameBridge"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ "${1:-}" == "--install" ]]; then
  dest="$HOME/Applications/GameBridge.app"
  if [[ -e "$dest" ]] && [[ "$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")" != local.gamebridge.launcher ]]; then
    echo '이미 다른 GameBridge 앱이 있습니다.' >&2
    exit 1
  fi
  mkdir -p "$HOME/Applications"
  ditto "$app" "$dest"
  codesign --verify --strict "$dest"
fi
