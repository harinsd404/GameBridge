#!/bin/zsh -f
# Local full build. No games, user profiles, bottles or live installations are packaged.
set -euo pipefail
cd "${0:A:h}/.."
target="${1:A}"
payload="$PWD/build/EngineLab/payload"
mkdir -p "$payload" "$target/downloads"
if [[ ! -f "$payload/Proton-ish.zip" ]]; then
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 'https://github.com/MagnusPladsen/Proton-ish/releases/download/v1.0.87/Proton-ish.zip' -o "$payload/Proton-ish.zip"
fi
[[ "$(shasum -a 256 "$payload/Proton-ish.zip" | cut -d' ' -f1)" == 815caf3b57dffc64186e27a290833bad175e3b7d94d1eb7b1b75ed7071d2ff9d ]] || exit 1
if [[ ! -f "$payload/Steam.dmg" ]]; then
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 https://cdn.fastly.steamstatic.com/client/installer/steam.dmg -o "$payload/Steam.dmg"
fi
ditto --noextattr --norsrc "$payload/Steam.dmg" "$target/Steam.dmg"
manifest="$PWD/build/EngineLab/engine-r29.json"
unzip -p "$payload/Proton-ish.zip" 'Proton-ish.app/Contents/Resources/NotProtonApp_NotProtonApp.bundle/Contents/Resources/payload/highball-engines/x64-crossover26.3-r29.json' >"$manifest"
python3 Engine/payload.py "$manifest" "$payload/downloads" "$target/downloads"
