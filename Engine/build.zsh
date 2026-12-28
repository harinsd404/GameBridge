#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
output="${1:?output directory required}"
mkdir -p "$output"
output="${output:A}"
lab="$PWD/build/EngineLab"
mkdir -p "$lab"
archive="$lab/dxmt.tar.gz"
commit=5c50790b488334dc4ba300c2500ba4680315fa1c
if [[ ! -f "$archive" ]]; then
    curl --proto '=https' --proto-redir '=https' -fsSL "https://codeload.github.com/gauthierpiarrette/dxmt/tar.gz/$commit" -o "$archive.tmp"
    mv "$archive.tmp" "$archive"
fi
check() { [[ "$(shasum -a 256 "$1" | cut -d' ' -f1)" == "$2" ]] || { echo "Unexpected build input: $1" >&2; exit 1; } }
check "$archive" 02bad88b7e9fcc61e78b54719de0245d5637cdb4189d119e2529a770c1a8bc5e
base="${HIGHBALL_ENGINE:-$HOME/Library/Application Support/Highball/engines/x64-crossover26.3-r29}"
stock="$base/renderers/dxmt/wine/x86_64-unix/winemetal.so"
check "$stock" 3d5cc9c4b8e5c9f5c12407d4726c5d93fc70535a43590a9c4799d7e00849fd5d
wlib="$base/engine/lib/wine/x86_64-unix"
work=$(mktemp -d "$lab/source.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
tar xzf "$archive" --strip-components=1 -C "$work"
src="$work/src/winemetal"
python3 Engine/renderer.py "$src/unix/winemetal_unix.c" "$src/unix/gamebridge.c"
flags=()
if [[ -n "${GB_MEASURE:-}" ]]; then flags+=("-DGB_MEASURE=\"$GB_MEASURE\"");fi
for module in winemetal FrameMeter; do
if [[ "$module" == FrameMeter ]];then flags=(-DGB_METER_ONLY);fi
clang -target x86_64-apple-macos15.0 -fblocks -fno-objc-arc -DNDEBUG -O3 -Wall -fno-strict-aliasing \
    -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations "${flags[@]}" \
    -x objective-c -I"$work/src/airconv" -I"$src" -I"$work/include" \
    -c "$src/unix/gamebridge.c" -o "$work/metal.o"
clang -target x86_64-apple-macos15.0 -dynamiclib -Wl,-headerpad_max_install_names \
    -Wl,-install_name,@rpath/GameBridgeMetal.so -Wl,-rpath,@loader_path/ -Wl,-rpath,@loader_path/../../ \
    "$work/metal.o" "$wlib/winemac.so" "$wlib/ntdll.so" "$stock" \
    -framework CoreFoundation -framework Metal -framework MetalFX -framework Foundation \
    -framework CoreGraphics -framework QuartzCore -framework ColorSync -framework Cocoa -lobjc \
    -o "$output/$module.so"
install_name_tool -change @rpath/winemetal.so @loader_path/HighballMetal.dylib "$output/$module.so"
codesign --force --sign - "$output/$module.so"
codesign --verify --strict "$output/$module.so"
done
# Ship the matching DXMT code and build recipe with the independent Wine module.
mkdir -p "$work/GameBridgeMetal/Engine" "$work/GameBridgeMetal/build/EngineLab"
cp Engine/{build.zsh,renderer.py,Measure.h,Frames.h} "$work/GameBridgeMetal/Engine/"
cp "$work/LICENSE" "$work/COPYING.LIB" "$work/GameBridgeMetal/"
cp "$archive" "$work/GameBridgeMetal/build/EngineLab/dxmt.tar.gz"
cp "$src/unix/gamebridge.c" "$work/GameBridgeMetal/"
cat > "$work/GameBridgeMetal/README.txt" <<'DOC'
GameBridge Metal for Highball x64 r29
Derived from DXMT 5c50790b488334dc4ba300c2500ba4680315fa1c.
Copyright (c) 2023-2026 Feifan He for CodeWeavers.
GameBridge modifications, December 2026, LGPL-2.1-or-later.
Changes batch adjacent Metal resource declarations and skip duplicate render state assignments.
FrameMeter keeps the original command encoder and optionally samples drawable presentation times.
See LICENSE and COPYING.LIB. The original renderer is still required for shader
compilation and cache operations. To rebuild from this folder with Xcode and Python 3,
install Highball x64-crossover26.3-r29, then run /bin/zsh Engine/build.zsh output.
HIGHBALL_ENGINE can point to another local installation of that same engine.
Disable this renderer in GameBridge before replacing the derived winemetal.so.
DOC
(cd "$work" && /usr/bin/zip -qr "$output/GameBridgeMetal-source.zip" GameBridgeMetal)
