#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
app="${1:A}"
wrapper="${app:h}/GameBridge Installer.app"
if [[ -e "$wrapper" ]];then
  [[ ! -L "$wrapper" && "$(plutil -extract CFBundleIdentifier raw "$wrapper/Contents/Info.plist")" == local.gamebridge.installer ]]
  rm -r -- "$wrapper"
fi
[[ ! -L "$wrapper" ]]
bin="$wrapper/Contents/MacOS"
resources="$wrapper/Contents/Resources"
mkdir -p "$bin" "$resources"
plist="$wrapper/Contents/Info.plist"
cp "$app/Contents/Info.plist" "$plist"
# Keep the installer out of the app's update and launch identity.
for key in $(/usr/libexec/PlistBuddy -c Print "$plist" | awk '/^    SU[A-Za-z]+ =/ {print $1}');do
  plutil -remove "$key" "$plist"
done
plutil -replace CFBundleIdentifier -string local.gamebridge.installer "$plist"
plutil -replace CFBundleExecutable -string GameBridgeInstaller "$plist"
plutil -replace CFBundleName -string 'GameBridge Installer' "$plist"
plutil -remove NSMicrophoneUsageDescription "$plist"
cp "$app/Contents/Resources/GameBridge.icns" "$resources/"
ditto "$app" "$resources/GameBridge.app"
swiftc -target arm64-apple-macos15.0 -O -whole-module-optimization -file-prefix-map "$PWD=." \
    Setup/Installer.swift Sources/AppLocation.swift -o "$bin/GameBridgeInstaller"
codesign --force --sign - "$wrapper"
codesign --verify --strict --deep "$wrapper"
codesign --verify --strict --deep "$resources/GameBridge.app"
