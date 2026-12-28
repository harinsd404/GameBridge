#!/bin/zsh -f
# Verify the mounted volume. Check first install and conflicting apps in a disposable home.
set -euo pipefail
cd "${0:A:h}/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
folder="$PWD/build/Release/v$version"
name="GameBridge-$version-arm64.dmg"
(cd "$folder" && shasum -a 256 -c SHA256SUMS)
root=$(mktemp -d "${TMPDIR:-/tmp}/GBDisk.XXXXXXXX")
mkdir "$root/volume" "$root/home"
mounted=0
cleanup() {
  if (( mounted ));then hdiutil detach "$root/volume" >/dev/null || return 1;fi
  [[ "$root" == */GBDisk.???????? ]] && rm -r -- "$root"
}
trap cleanup EXIT
hdiutil attach -nobrowse -noautoopen -readonly -mountpoint "$root/volume" "$folder/$name" >/dev/null
mounted=1
app="$root/volume/GameBridge.app"
res="$app/Contents/Resources"
codesign --verify --strict --deep "$app"
[[ -s "$res/GameBridge.icns" && -f "$root/volume/.DS_Store" ]]
[[ -z "$(find "$app" -iname '*Proton*.app' -o -iname 'Proton-ish.zip' -o -name 'NotProtonApp')" ]]
[[ -z "$(grep -E 'download_proton|prepare_proton|open "\$pi"' "$res/prepare.zsh")" ]]
"$app/Contents/MacOS/GameBridge" --check-proton-components
/bin/zsh -f "$res/desktop.zsh" --verify-bundle
export HOME="$root/home"
dest="$HOME/Applications/GameBridge.app"
/bin/zsh -f "$res/desktop.zsh" --copy
[[ ! -e "$HOME/Applications/Proton-ish.app" && ! -e "$HOME/Library/Application Support/protonish" ]]
# Compare framework aliases as links, without descending into Versions/Current twice.
python3 - "$app" "$dest" <<'PY'
from pathlib import Path
import filecmp, os, stat, sys
source, dest = map(Path, sys.argv[1:])
def tree(root):
    return {p.relative_to(root):stat.S_IFMT(p.lstat().st_mode) for p in root.rglob("*")}
files = tree(source)
if files != tree(dest):
    raise SystemExit("Installed file list differs")
for name, kind in files.items():
    a, b = source / name, dest / name
    if stat.S_ISLNK(kind) and os.readlink(a) != os.readlink(b):
        raise SystemExit(f"Installed link differs: {name}")
    if stat.S_ISREG(kind) and not filecmp.cmp(a, b, shallow=False):
        raise SystemExit(f"Installed file differs: {name}")
PY
/bin/zsh -f "$res/desktop.zsh" --copy
[[ ! -e "$HOME/Library/Application Support/GameBridge/Backups" ]]
mv "$dest" "$HOME/installed"
mkdir -p "$dest"
echo preserve > "$dest/check"
if /bin/zsh -f "$res/desktop.zsh" --copy;then exit 1;fi
[[ "$(<"$dest/check")" == preserve ]]
echo 'DMG, embedded components, isolated copy, repeat install and conflict checks passed.'
