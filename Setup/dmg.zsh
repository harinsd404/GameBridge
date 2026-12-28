#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
out="$PWD/build/Release/v$version"
name="GameBridge-$version-arm64.dmg"
mkdir -p "$out" build/Disk
if [[ "${1:-}" != "--package-only" ]];then ./build.zsh --public;fi
app="$PWD/build/Full/GameBridge.app"
[[ "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == "$version" ]]
codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/GameBridge" --check-proton-components
[[ ! -e "$app/Contents/Resources/Payload" && ! -e "$app/Contents/Resources/NotProtonApp_NotProtonApp.bundle/Contents/Resources/payload" ]]
[[ ! -f "$out/appcast.xml" ]] || { echo 'A signed feed already exists. Increment the release version.' >&2; exit 1; }
Setup/installer.zsh "$app"
# Sparkle updates install the launcher directly and never replace it with the DMG installer.
update="GameBridge-$version-update.zip"
ditto -c -k --keepParent --noextattr --norsrc "$app" "$out/$update"
rsvg-convert Art/Install.svg -o build/Disk/Install.png
rsvg-convert -z 2 Art/Install.svg -o build/Disk/Install@2x.png
if command -v dmgbuild >/dev/null;then builder=(dmgbuild);else builder=(uvx --from dmgbuild==1.6.7 dmgbuild);fi
"${builder[@]}" -s Setup/dmg.py "GameBridge" "$out/$name"
hdiutil verify "$out/$name"
(cd "$out" && shasum -a 256 "$name" "$update" > SHA256SUMS && ls -lh "$name")
Tests/DiskImage.zsh
