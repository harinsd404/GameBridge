#!/bin/zsh -f
# Bundled installer. Uses the same pinned dependencies as the terminal release.
emulate -LR zsh
set -euo pipefail
resources="${0:A:h}"
source "$resources/prepare.zsh" --load-library
embedded="$resources/Payload"
source_app="${resources:h:h}"
pi="$source_app"
prepare_kit() {
  if [[ ! -d "$embedded" ]]; then
    say "내장 Proton-ish용 실행 파일을 확인하고 있어요."
    fetch 'https://github.com/MagnusPladsen/Proton-ish/releases/download/v1.0.87/Proton-ish.zip' "$scratch/proton.zip" "$pi_sha"
    local bundle=NotProtonApp_NotProtonApp.bundle
    /usr/bin/unzip -oq "$scratch/proton.zip" "Proton-ish.app/Contents/Resources/$bundle/*" -d "$scratch/files" ||
      fail "Proton-ish 구성 요소를 열지 못했습니다."
    pi="$scratch/kit"
    mkdir -p "$pi/Contents/Resources"
    mv "$scratch/files/Proton-ish.app/Contents/Resources/$bundle" "$pi/Contents/Resources/"
    "$source_app/Contents/MacOS/GameBridge" --check-proton-components "$pi/Contents/Resources" ||
      fail "실행 구성 요소 검사에 실패했습니다."
  fi
  check_helper "$pi" || fail "Highball 구성 요소를 확인하지 못했습니다."
}
wait_for_user() {
  local response
  say "GB_NEXT $1"
  IFS= read -r response && [[ "$response" == continue ]] || fail "설치를 중단했습니다."
}
if [[ -d "$embedded" ]]; then
  fetch() {
    local file
    case "$2" in
      "$scratch/steam.dmg") file="$embedded/Steam.dmg" ;;
      *) fail "알 수 없는 구성 요소입니다." ;;
    esac
    [[ -f "$file" && ! -L "$file" ]] || fail "앱에 설치 파일이 없습니다."
    if [[ -n "${3:-}" ]];then verify_hash "$file" "$3" || fail "설치 파일이 손상됐습니다.";fi
    ditto "$file" "$2"
  }
fi
install_from_bundle() {
  say "앱에 든 Wine 11과 그래픽 구성 요소를 확인하고 있습니다."
  local staging="$scratch/Highball"
  mkdir -p "$staging"
  ditto "$embedded/downloads" "$staging/downloads"
  # Highball verifies each archive against the pinned manifest before use.
  HIGHBALL_HOME="$staging" "$helper" install --manifest "$manifest" ||
    fail "Highball 엔진을 준비하지 못했습니다."
  verify_hash "$staging/engines/$build_id/engine/bin/wine" "$loader_sha" ||
    fail "Wine 실행 파일이 배포본과 다릅니다."
  mkdir -p "$highball/engines"
  [[ ! -e "$engine" && ! -L "$engine" ]] || fail "이미 설치된 엔진이 있습니다. 다시 확인해 주세요."
  mv -n "$staging/engines/$build_id" "$engine"
  [[ ! -d "$staging/engines/$build_id" ]] || fail "엔진을 저장하지 못했습니다."
}
install_self() {
  [[ "$source_app" -ef "$gamebridge" ]] && return 0
  [[ "$source_app" -ef /Applications/GameBridge.app ]] && { gamebridge="$source_app"; return 0; }
  [[ ! -L "$gamebridge" && ! -L "$root/Backups" ]] || fail "연결된 다른 앱을 덮어쓰지 않았습니다."
  local backup="" old="" build runtime_pid
  build="$(info "$source_app" CFBundleVersion)"
  if [[ -e "$gamebridge" ]]; then
    [[ "$(info "$gamebridge" CFBundleIdentifier)" == local.gamebridge.launcher ]] ||
      fail "같은 이름의 다른 앱을 보존했습니다."
    old="$(info "$gamebridge" CFBundleVersion)"
    [[ "$old" == <-> && "$build" == <-> ]] || fail "기존 앱의 버전을 확인할 수 없습니다."
    if (( old >= build )) && signed_app "$gamebridge" local.gamebridge.launcher;then return 0;fi
    (( old <= build )) || fail "기존 앱이 더 최신이어서 교체하지 않았습니다."
    # A namesake in another folder, a helper, or the installer must not block updates.
    for runtime_pid in $(pgrep -x -u "$UID" GameBridge 2>/dev/null || true);do
      if [[ "$(ps -p "$runtime_pid" -o comm= 2>/dev/null)" == "$gamebridge/Contents/MacOS/GameBridge" ]];then
        fail "기존 GameBridge를 ⌘Q로 종료해 주세요."
      fi
    done
  fi
  ditto "$source_app" "$scratch/GameBridge.app" || fail "응용 프로그램을 복사할 공간과 폴더 권한을 확인하세요."
  signed_app "$scratch/GameBridge.app" local.gamebridge.launcher || fail "복사한 앱의 서명 확인에 실패했습니다."
  if [[ -d "$gamebridge" ]];then
    mkdir -p "$root/Backups"
    backup="$root/Backups/GameBridge-$(date +%Y%m%d-%H%M%S)-$$.backup"
    mv "$gamebridge" "$backup" || fail "구버전을 보존했습니다. 응용 프로그램 폴더 쓰기 권한을 확인해 주세요."
  fi
  if ! mv -n "$scratch/GameBridge.app" "$gamebridge" || [[ -d "$scratch/GameBridge.app" ]];then
    if [[ -n "$backup" && ! -e "$gamebridge" ]];then mv "$backup" "$gamebridge";fi
    fail "앱을 설치하지 못했습니다."
  fi
}
# The in-app manager uses only the dedicated Steam copy. A legacy installation
# pointing elsewhere belongs to its user and must not be reassigned.
check_target() {
  local previous
  previous=$(defaults read "$domain" steamAppPath 2>/dev/null || true)
  [[ -z "$previous" || "$previous" == "$client" ]] || fail "다른 Steam의 Proton-ish 연결을 보존했습니다. 기존 연결을 먼저 확인해 주세요."
  [[ ! -L "$client" && ! -L "$root/Client" && ! -L "$root" && ! -L "$store" ]] || fail "전용 Steam 경로를 확인하세요."
}
link_embedded() {
  local need_steam=0 need_engine=0 response
  integrated || need_steam=1
  registered || need_engine=1
  if (( need_steam || need_engine )); then
    check_target
    while pgrep -x -u "$UID" steam_osx >/dev/null;do wait_for_user "게임을 저장한 후 Steam을 ⌘Q로 종료하세요.";done
    say "GB_LINK $need_steam $need_engine"
    IFS= read -r response && [[ "$response" == linked ]] || fail "내장 Proton-ish 연결을 확인해 주세요."
    integrated && registered || fail "Steam 또는 Highball 등록을 확인하지 못했습니다."
  fi
}
migrate_previous() {
  local legacy="$apps/Proton-ish.app" record="$store/app-executable" original previous backup
  original="$legacy/Contents/MacOS/NotProtonApp"
  [[ -f "$record" && ! -L "$record" && ! -L "$store" && ! -L "$root/Backups" && ! -L "$legacy" ]] || return 0
  [[ "$(<"$record")" == "$original" && "$(<"$store/dylib.version")" == 1.0.87 ]] || return 0
  previous=$(defaults read "$domain" steamAppPath 2>/dev/null || true)
  [[ "$previous" == "$client" ]] || return 0
  if pgrep -x -u "$UID" NotProtonApp >/dev/null;then fail "기존 Proton-ish를 ⌘Q로 종료한 뒤 다시 시도하세요.";fi
  signed_app "$legacy" "$domain" && verify_hash "$original" 8b9f10f7e02e16b05c55ae745269169116fd7a392925b038ae801efea0072b51 || return 0
  mkdir -p "$root/Backups"
  backup="$root/Backups/Proton-ish-1.0.87-$(date +%Y%m%d-%H%M%S)-$$.backup"
  cp "$record" "$scratch/record"
  print -rn -- "$gamebridge/Contents/MacOS/GameBridge" > "$scratch/new-record"
  cmp -s "$scratch/record" "$record" || fail "실행 경로가 변경되었습니다."
  mv "$scratch/new-record" "$record"
  if ! mv -n "$legacy" "$backup" || [[ -e "$legacy" ]];then
    mv "$scratch/record" "$record"
    fail "기존 Proton-ish를 백업하지 못했습니다."
  fi
}
desktop_setup() {
  [[ "$(/usr/bin/uname -m)" == arm64 && "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ]] ||
    fail "Apple Silicon 맥과 macOS 15 이상이 필요합니다."
  (( EUID != 0 )) || fail "관리자 권한 없이 열어 주세요."
  signed_app "$source_app" local.gamebridge.launcher || fail "GameBridge 앱 서명을 확인하지 못했습니다."
  if [[ "$1" == --install && -n "${2:-}" ]];then
    [[ "$2" =~ '^GameBridge\.[0-9A-F]{8}$' ]] || fail "설치 경로 오류"
    scratch="${TMPDIR:-/tmp}/$2"
    mkdir -m 700 "$scratch" || fail "설치 임시 폴더를 만들지 못했습니다."
  else
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/GameBridge.XXXXXXXX")
  fi
  trap cleanup EXIT
  trap 'exit 130' INT TERM HUP
  if [[ "$1" == --verify-bundle ]];then
    prepare_kit
    download_steam
    engine="$scratch/verify/engines/$build_id"
    highball="$scratch/verify"
    if [[ -d "$embedded/downloads" ]]; then
      install_from_bundle
    else
      HIGHBALL_HOME="$highball" "$helper" install --manifest "$manifest" > "$scratch/download.log" ||
        fail "Highball 다운로드 또는 검증 실패"
      verify_hash "$engine/engine/bin/wine" "$loader_sha" || fail "Wine 파일 확인 실패"
    fi
    say "✓ 설치 파일 확인 완료"
    return 0
  fi
  [[ "$1" == --install || "$1" == --copy ]] || fail "이 설치 도구는 GameBridge 안에서만 사용합니다."
  [[ ! -L "$root" ]] || fail "GameBridge 폴더를 확인하세요."
  mkdir -p "$apps" "$root"
  if [[ "$1" == --copy ]];then
    if [[ ! -e "$gamebridge" && ! -L "$gamebridge" && "$(info /Applications/GameBridge.app CFBundleIdentifier)" == local.gamebridge.launcher ]];then
      gamebridge=/Applications/GameBridge.app
    fi
    say "GameBridge를 응용 프로그램 폴더에 설치하고 있어요."
    install_self
    signed_app "$gamebridge" local.gamebridge.launcher || fail "설치된 앱을 확인할 수 없습니다."
    "$gamebridge/Contents/MacOS/GameBridge" --check-proton-components || fail "내장 Proton-ish 확인에 실패했습니다."
    if integrated && registered;then migrate_previous;fi
    say "✓ 앱 복사 완료"
    return 0
  fi
  if [[ "$source_app" -ef /Applications/GameBridge.app ]];then gamebridge="$source_app";fi
  [[ "$gamebridge" -ef "$source_app" ]] || fail "설치된 GameBridge에서 진행하세요."
  check_target
  say "[1/5] Rosetta 확인"
  if ! rosetta;then
    # An Intel-only helper lets macOS present Apple's own install and license dialog.
    open -W "$source_app/Contents/Helpers/RosettaCheck.app" || true
    rosetta || fail "Apple의 Rosetta 설치를 완료하고 다시 시도하세요."
  fi
  say "[2/5] Steam 준비"
  prepare_steam
  say "[3/5] Highball과 Wine 준비"
  if ! integrated || ! registered;then prepare_kit;fi
  prepare_engine
  say "[4/5] Steam 연결"
  link_embedded
  say "[5/5] GameBridge 설치 확인"
  check_all || fail "확인이 필요한 항목을 점검한 뒤 다시 시도하세요."
  migrate_previous
  say "✓ 설치 완료"
}
desktop_setup "${1:-}" "${2:-}"
