#!/bin/zsh
# Fetch missing components for the current user. Preserve an existing prefix.
set -euo pipefail
cd "${0:A:h}"
source ./env.zsh
mkdir -p "$GBROOT/Logs" "$E/v10"
if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo 'Rosetta가 필요합니다. macOS에서 Rosetta를 설치한 뒤 다시 실행하세요.' >&2
  exit 1
fi
cache="$HOME/Library/Caches/GameBridge"
mkdir -p "$cache"
fetch() {
  curl --proto '=https' --proto-redir '=https' --fail --location --retry 2 --output "$cache/$1" "$2"
  echo "$3  $cache/$1" | shasum -a 256 -c -
}
if [[ ! -x "$E/v10/wswine.bundle/bin/wine" ]]; then
  fetch wine.txz https://github.com/Sikarugir-App/Engines/releases/download/v1.0/WS12WineSikarugir10.0_8.tar.xz 2a6bcf2a3bf13cddf825599b6bc1e3659cbf71e1282c6d77141a92f6ac8d4c68
  tar -xf "$cache/wine.txz" -C "$E/v10"
fi
if [[ ! -f "$E/Frameworks/libinotify.0.dylib" || ! -f "$E/SharedSupport/renderer/dxmt/version" ]]; then
  fetch runtime.txz https://github.com/Sikarugir-App/Template/releases/download/v1.0/Template-1.0.31.tar.xz 39f8d3ee1bfbb6f106cddef7a6106159b49d4ac5427e7f138f1284e7091a81f5
  t=Template-1.0.31.app/Contents
  tar -xf "$cache/runtime.txz" -C "$E" --strip-components=2 "$t/Frameworks" "$t/SharedSupport/renderer/dxmt" "$t/SharedSupport/renderer/d9vk" "$t/Resources/vulkan"
fi
if [[ ! -e "$WINEPREFIX/system.reg" ]]; then
  wine wineboot -i
  for folder in Desktop Documents Downloads Music Pictures Videos; do
    f="$WINEPREFIX/drive_c/users/$USER/$folder"
    if [[ -L "$f" ]]; then unlink "$f"; mkdir -p "$f"; fi
  done
  for font in 'Malgun Gothic' 'Gulim' '맑은 고딕'; do
    wine reg add 'HKCU\Software\Wine\Fonts\Replacements' /v "$font" /t REG_SZ /d 'Apple SD Gothic Neo' /f
  done
fi
if [[ ! -e "$WINEPREFIX/drive_c/GameBridge/GraphicsTest.exe" ]]; then
  mkdir -p "$WINEPREFIX/drive_c/GameBridge"
  cp GraphicsTest.cs "$WINEPREFIX/drive_c/GameBridge/"
  (cd "$WINEPREFIX/drive_c/GameBridge" && wine "$E"/v10/wswine.bundle/share/wine/mono/*/lib/mono/4.5/mcs.exe -platform:x64 GraphicsTest.cs)
fi
if [[ ! -f "$STEAM/steam.exe" && ! -f "$STEAM/Steam.exe" ]]; then
  curl --proto '=https' --proto-redir '=https' --fail --location --retry 2 --output "$cache/SteamSetup.exe" https://cdn.akamai.steamstatic.com/client/installer/SteamSetup.exe
  wine "$cache/SteamSetup.exe" /S
  wine reg delete 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' /v Steam /f || true
fi
(cd "$WINEPREFIX/drive_c/GameBridge" && wine GraphicsTest.exe)
echo 'GameBridge 실행 환경을 확인했습니다.'
