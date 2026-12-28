#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
out="$PWD/build"
mode="${1:-}"
if [[ "$mode" == --full || "$mode" == --public ]]; then
  out="$out/Full"
  shift
fi
app="$out/GameBridge.app"
if [[ -d "$app" && ! -L "$app" && "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.gamebridge.launcher ]]; then
  rm -r -- "$app"
fi
[[ ! -e "$app" && ! -L "$app" ]] || exit 1
bin="$app/Contents/MacOS"
res="$app/Contents/Resources"
icons="$PWD/build/GameBridge.iconset"
mkdir -p "$bin" "$res" "$icons"
cp Info.plist "$app/Contents/"
for size in 16 32 128 256 512; do
  sips -Z "$size" Art/GameBridge.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  sips -Z $((size * 2)) Art/GameBridge.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$res/GameBridge.icns"
sips -Z 144 Art/GameBridge.png --out "$res/Brand.png" >/dev/null
for name in Peak Repo; do
  rsvg-convert "Art/$name.svg" -o "$res/$name.png"
done
cp Setup/desktop.zsh "$res/"
# Keep the terminal-only standalone installer out of the desktop app.
awk '/^download_proton\(\)|^prepare_proton\(\)|^connect_steam\(\)/ {skip=1}
     /^check_helper\(\)|^prepare_engine\(\)/ {skip=0}
     !skip {print}' Setup/prepare.zsh > "$res/prepare.zsh"
zsh -nf "$res/prepare.zsh"
helper="$app/Contents/Helpers/RosettaCheck.app/Contents"
mkdir -p "$helper/MacOS"
clang -target x86_64-apple-macos15.0 -Os Setup/RosettaCheck.c -o "$helper/MacOS/RosettaCheck"
cat > "$helper/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.gamebridge.rosetta</string>
<key>CFBundleExecutable</key><string>RosettaCheck</string>
<key>CFBundleName</key><string>GameBridge Rosetta</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSBackgroundOnly</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "${helper:h}"
Engine/proton.zsh "$res" "$mode"
Setup/sparkle.zsh "$app"
if [[ "$mode" == --full ]]; then
  Engine/package.zsh "$res/Payload"
fi
if [[ "$out" == "$PWD/build/Full" || -n "${HIGHBALL_ENGINE:-}" || -d "$HOME/Library/Application Support/Highball/engines/x64-crossover26.3-r29" ]];then
  unset GB_MEASURE
  Engine/build.zsh "$res/Metal"
fi
swiftc -target arm64-apple-macos15.0 -file-prefix-map "$PWD"=. -O -whole-module-optimization -I build/ProtonKit -L build/ProtonKit -lProtonKit \
  -F build/Sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks Sources/*.swift -o "$bin/GameBridge"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
"$bin/GameBridge" --check-proton-components
if [[ "${1:-}" == "--install" ]]; then
  Setup/installer.zsh "$app"
  open -n "$out/GameBridge Installer.app"
fi
