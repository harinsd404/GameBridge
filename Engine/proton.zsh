#!/bin/zsh -f
# Pin both source and its official binary resources. No separate app or updater ships.
set -euo pipefail
cd "${0:A:h}/.."
res="${1:A}"
lab="$PWD/build/EngineLab"
out="$PWD/build/ProtonKit"
mkdir -p "$lab/payload" "$out" "$res/ProtonSource"
archive="$lab/Proton-ish-1.0.87.tar.gz"
binary="$lab/payload/Proton-ish.zip"
get() {
    local file="$1" expected="$2" url="$3"
    if [[ ! -f "$file" ]]; then
        curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 "$url" -o "$file.part"
        mv "$file.part" "$file"
    fi
    [[ "$(shasum -a 256 "$file" | cut -d' ' -f1)" == "$expected" ]] || { echo "Unexpected Proton-ish archive" >&2; exit 1; }
}
get "$archive" b4cfce9923d96de6347168b243cbdf119c709c43bd5ee997a05ca7275c708587 https://codeload.github.com/MagnusPladsen/Proton-ish/tar.gz/refs/tags/v1.0.87
get "$binary" 815caf3b57dffc64186e27a290833bad175e3b7d94d1eb7b1b75ed7071d2ff9d https://github.com/MagnusPladsen/Proton-ish/releases/download/v1.0.87/Proton-ish.zip
work=$(mktemp -d "$lab/ProtonKit.XXXXXXXX")
trap 'rm -r -- "$work"' EXIT
tar -xzf "$archive" -C "$work" --strip-components 1
src="$work/app/Sources/NotProtonApp"
bundle=NotProtonApp_NotProtonApp.bundle
if [[ "${2:-}" == --public ]]; then
    # Keep manager code, manifests and localization in the public DMG.
    # Runtime binaries are retrieved from the official release during setup.
    unzip -oq "$binary" "Proton-ish.app/Contents/Resources/$bundle/*" -x "*/Resources/payload/*" -d "$work"
    tar czf "$res/ProtonSource/Proton-ish-app-1.0.87.tar.gz" -C "$work" app ntdll-patch
else
    unzip -oq "$binary" "Proton-ish.app/Contents/Resources/$bundle/*" -d "$work"
    cp "$archive" "$res/ProtonSource/"
fi
ditto "$work/Proton-ish.app/Contents/Resources/$bundle" "$res/$bundle"
cp "$work"/{NOTICE,LICENSE*} Engine/{proton.zsh,ProtonKit.swift} "$res/ProtonSource/"
# Keep the upstream executable's prefix-rebuild command. The GUI belongs to GameBridge.
sed -n '1p;/^enum RebuildPrefixCommand/,$p' "$src/Support/Launch.swift" > "$work/PrefixCommand.swift"
sed 's@Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? fallback@"1.0.87"@' "$src/SystemStatus.swift" > "$work/SystemStatus.swift"
sed 's@UserDefaults.standard.string(forKey: appPathKey).* ?? defaultApp@SupportPaths.applicationSupport.appending(path: "GameBridge/Client/Steam.app")@' "$src/Support/SupportPaths.swift" > "$work/SupportPaths.swift"
grep -q '"1.0.87"' "$work/SystemStatus.swift"
grep -q 'GameBridge/Client/Steam.app' "$work/SupportPaths.swift"
key=$( { shasum -a 256 "$archive" Engine/{proton.zsh,ProtonKit.swift}; swiftc --version; } | shasum -a 256 )
if [[ -s "$out/libProtonKit.a" && -s "$out/ProtonKit.swiftmodule" && -f "$out/key" && "$(cat "$out/key")" == "$key" ]];then exit 0;fi
setopt extendedglob
swiftc -swift-version 6 -target arm64-apple-macos15.0 -file-prefix-map "$PWD"=. -parse-as-library -O -whole-module-optimization \
  -module-name ProtonKit -emit-module -emit-module-path "$out/ProtonKit.swiftmodule" \
  -emit-library -static -o "$out/libProtonKit.a" \
  "$src"/Model/*.swift "$src"/Support/^(AppUpdater|SupportPaths|Launch).swift \
  "$src"/Views/*.swift "$src/PrefixesModel.swift" "$work"/*.swift Engine/ProtonKit.swift
print -r -- "$key" > "$out/key"
