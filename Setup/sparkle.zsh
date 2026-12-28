#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
dest="${1:A}/Contents"
mkdir -p build/Sparkle "$dest/Frameworks" "$dest/Resources"
cd build/Sparkle
archive=Sparkle-2.10.0.tar.xz
if [[ ! -f "$archive" ]];then
  curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 "https://github.com/sparkle-project/Sparkle/releases/download/2.10.0/$archive" -o "$archive.part"
  mv "$archive.part" "$archive"
fi
echo "c2bf58aa8387266ac179357b1415d6f2635f044da8be41042af32425dae6da0c  $archive" | shasum -a 256 -c -
tar xf "$archive" Sparkle.framework bin LICENSE
codesign --verify --deep --strict Sparkle.framework
ditto Sparkle.framework "$dest/Frameworks/Sparkle.framework"
cp LICENSE "$dest/Resources/Sparkle-LICENSE"
