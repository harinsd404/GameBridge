#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
setopt extendedglob
swiftc -target arm64-apple-macos15.0 -I build/ProtonKit -L build/ProtonKit -lProtonKit \
  -F build/Sparkle -framework Sparkle -Xlinker -rpath -Xlinker "$PWD/build/Sparkle" \
  Sources/*.swift~Sources/Main.swift Tests/Features.swift -o build/feature-checks
build/feature-checks

# Run the setup button from a separate signed copy with no real Steam,
# permission changes, downloads, network or writes to the user's profile.
fixture=$(mktemp -d "/tmp/GBSession.XXXXXXXX")
trap 'rm -r -- "$fixture"' EXIT
app="$fixture/AppTranslocation/123/d/GameBridge.app"
home="$fixture/Home"
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res" "$home"
cp Info.plist "$app/Contents/"
cp build/feature-checks "$app/Contents/MacOS/GameBridge"
cp Setup/{prepare,desktop}.zsh "$res/"
cat >> "$res/prepare.zsh" <<'SH'
[[ "$HOME" == "$GB_FIXTURE_HOME" && "$HOME" == /tmp/GBSession.????????/Home ]] || exit 1
domain=local.gamebridge.fixture
rosetta() { return 0; }
prepare_steam() {
  wait_for_user "Steam fixture"
  local dylib="$client/Contents/MacOS/protonish.dylib"
  mkdir -p "$client/Contents/MacOS"
  touch "$dylib"
  plutil -create xml1 "$client/Contents/Info.plist"
  plutil -insert CFBundleIdentifier -string com.valvesoftware.steam "$client/Contents/Info.plist"
  plutil -insert LSEnvironment -dictionary "$client/Contents/Info.plist"
  plutil -insert LSEnvironment.DYLD_INSERT_LIBRARIES -string "$dylib" "$client/Contents/Info.plist"
}
integrated() { return 0; }
registered() { return 0; }
prepare_engine() {
  mkdir -p "$store/bridge" "$store/runners/highball-test/root/bin"
  touch "$store/bridge/steamclient64.dll" "$store/runners/highball-test/root/bin/wine"
  chmod 700 "$store/runners/highball-test/root/bin/wine"
}
check_all() { [[ "$gamebridge" -ef "$source_app" ]]; }
SH
codesign --force --sign - "$app"
if [[ -e /Applications/GameBridge.app ]]; then
  mkdir -p "$home/Applications"
  ditto "$app" "$home/Applications/GameBridge.app"
fi
for pass in 1 2;do
  HOME="$home" CFFIXED_USER_HOME="$home" GB_FIXTURE_HOME="$home" "$app/Contents/MacOS/GameBridge" --first-run
done
