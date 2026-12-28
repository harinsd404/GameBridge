#!/bin/zsh -f
set -euo pipefail
cd "${0:A:h}/.."
setopt extendedglob
swiftc -target arm64-apple-macos15.0 -I build/ProtonKit -L build/ProtonKit -lProtonKit \
  -F build/Sparkle -framework Sparkle -Xlinker -rpath -Xlinker "$PWD/build/Sparkle" \
  Sources/*.swift~Sources/Main.swift Tests/Features.swift -o build/feature-checks
build/feature-checks
