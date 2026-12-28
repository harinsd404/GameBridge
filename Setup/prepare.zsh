#!/bin/zsh -f
# GameBridge 1.2.0 | per-user Mac Steam setup. No sudo, GUI scripting or login data.
emulate -LR zsh
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 022
version=1.2.0
release="https://github.com/somonox/GameBridge/releases/download/v$version"
gb_sha=2c8915146e7a15d93e0e14ea7e4933087133201d2608a007713fbf568afe462d
pi_sha=815caf3b57dffc64186e27a290833bad175e3b7d94d1eb7b1b75ed7071d2ff9d
helper_sha=67cc74c4f184d70f373afd3b962979965f23247523942e994961f2ed613f45ed
manifest_sha=47e81d6fd3e5f594f2a805d39e5982817b60a9e19a7521f2b3c51dfbbe3f5cc8
loader_sha=8cce786bce298f601a415f2e2952a82512c02243689df5b40e0af8e6e63991ca
build_id=x64-crossover26.3-r29
apps="$HOME/Applications"
support="$HOME/Library/Application Support"
root="$support/GameBridge"
gamebridge="$apps/GameBridge.app"
steam=/Applications/Steam.app
[[ -d "$steam" ]] || steam="$apps/Steam.app"
client="$root/Client/Steam.app"
inner="$support/Steam/Steam.AppBundle/Steam"
pi="$apps/Proton-ish.app"
if [[ ! -d "$pi" && -d /Applications/Proton-ish.app ]]; then pi=/Applications/Proton-ish.app; fi
domain=com.magnuspladsen.protonish
store="$support/protonish"
highball="$support/Highball"
if [[ -s "$highball/config.json" ]]; then
  configured=$(plutil -extract home raw "$highball/config.json" 2>/dev/null || true)
  if [[ "$configured" == /* && -d "$configured" ]]; then highball="$configured"; fi
fi
engine="$highball/engines/$build_id"
scratch=""
mounted=0
say() { print -r -- "$*"; }
fail() { print -ru2 -- "설치 중단 · $*"; exit 1; }
cleanup() {
  if (( mounted )); then
    hdiutil detach "$scratch/volume" >/dev/null 2>&1 || return 0
  fi
  if [[ -n "$scratch" && -d "$scratch" && "$scratch" == */GameBridge.???????? ]]; then
    /bin/rm -r -- "$scratch"
  fi
}
info() { plutil -extract "$2" raw "$1/Contents/Info.plist" 2>/dev/null || true; }
verify_hash() {
  local hash
  hash=$(shasum -a 256 "$1") || return 1
  [[ "${hash%% *}" == "$2" ]]
}
fetch() {
  curl --proto '=https' --proto-redir '=https' -fLSs --connect-timeout 20 --retry 2 --max-time 900 -o "$2" "$1" ||
    fail "다운로드에 실패했습니다. 인터넷 연결을 확인한 뒤 같은 명령을 다시 실행하세요."
  if [[ -n "${3:-}" ]]; then verify_hash "$2" "$3" || fail "다운로드 파일이 배포본과 다릅니다. 실행하지 않았습니다."; fi
}
valve_app() {
  codesign --verify --strict -R='anchor apple generic and identifier "com.valvesoftware.steam" and certificate leaf[subject.OU] = "MXGJJ98X76"' "$1" >/dev/null 2>&1
}
signed_app() { [[ "$(info "$1" CFBundleIdentifier)" == "$2" ]] && codesign --verify --strict --deep "$1" >/dev/null 2>&1; }
integrated() {
  local dylib="$client/Contents/MacOS/protonish.dylib"
  [[ -f "$dylib" && "$(info "$client" LSEnvironment.DYLD_INSERT_LIBRARIES)" == "$dylib" &&
     -f "$store/bridge/steamclient64.dll" && -f "$store/bridge/steamclient.dll" && -x "$store/highball-env" ]]
}
registered() {
  local entry
  [[ -s "$store/tools" ]] || return 1
  for entry in "$store"/runners/highball-*/root/bin/wine(N); do
    local key="${entry:h:h:h:t}"
    [[ -x "$entry" && -f "$highball/engines/${key#highball-}/manifest.json" ]] || continue
    grep -qF "protonish-$key" "$store/tools" && return 0
  done
  return 1
}
initialized() { [[ -x "$inner/Contents/MacOS/steam_osx" ]]; }
rosetta() { /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; }
wait_for_user() {
  print -n -- "$1 [Return] "
  local reply
  read -r reply </dev/tty || fail "터미널에서 다시 실행하세요."
}
report() {
  local title="$1"
  shift
  if "$@"; then say "✓ $title"; else say "– $title 확인 필요"; missing=1; fi
}
proton_ready() {
  if [[ -d "$gamebridge/Contents/Resources/NotProtonApp_NotProtonApp.bundle" ]]; then
    if [[ -d "$gamebridge/Contents/Resources/Payload" ]]; then
      check_helper "$gamebridge"
    else
      signed_app "$gamebridge" local.gamebridge.launcher &&
        "$gamebridge/Contents/MacOS/GameBridge" --check-proton-components >/dev/null
    fi
  else
    signed_app "$pi" "$domain"
  fi
}
check_all() {
  local missing=0
  report "Rosetta" rosetta
  report "Mac용 Steam" valve_app "$steam"
  report "Steam 업데이트" initialized
  report "Proton-ish" proton_ready
  report "전용 Steam 연결" integrated
  report "Highball 엔진 등록" registered
  report "GameBridge" signed_app "$gamebridge" local.gamebridge.launcher
  return $missing
}
download_steam() {
  say "  Valve에서 Steam을 받습니다."
  fetch 'https://cdn.fastly.steamstatic.com/client/installer/steam.dmg' "$scratch/steam.dmg"
  mkdir "$scratch/volume"
  hdiutil attach -nobrowse -noautoopen -readonly -mountpoint "$scratch/volume" "$scratch/steam.dmg" >/dev/null
  mounted=1
  valve_app "$scratch/volume/Steam.app" || fail "Valve 서명을 확인하지 못했습니다."
  ditto "$scratch/volume/Steam.app" "$scratch/Steam.app"
  hdiutil detach "$scratch/volume" >/dev/null
  mounted=0
  valve_app "$scratch/Steam.app" || fail "Steam 사본을 확인하지 못했습니다."
}
download_proton() {
  say "  Proton-ish 1.0.87을 받습니다."
  fetch 'https://github.com/MagnusPladsen/Proton-ish/releases/download/v1.0.87/Proton-ish.zip' "$scratch/proton.zip" "$pi_sha"
  ditto -x -k "$scratch/proton.zip" "$scratch/proton"
  signed_app "$scratch/proton/Proton-ish.app" "$domain" || fail "Proton-ish 파일 확인 실패"
}
download_gb() {
  local zip="GameBridge-$version-arm64.zip"
  if [[ -f "$script_dir/$zip" ]] && verify_hash "$script_dir/$zip" "$gb_sha"; then
    cp "$script_dir/$zip" "$scratch/app.zip"
  else
    fetch "$release/$zip" "$scratch/app.zip" "$gb_sha"
  fi
  ditto -x -k "$scratch/app.zip" "$scratch/gb"
  signed_app "$scratch/gb/GameBridge.app" local.gamebridge.launcher || fail "GameBridge 파일 확인 실패"
  [[ "$(info "$scratch/gb/GameBridge.app" CFBundleShortVersionString)" == "$version" ]] ||
    fail "GameBridge 앱과 설치 프로그램의 버전이 다릅니다."
}
check_helper() {
  local payload="$1/Contents/Resources/NotProtonApp_NotProtonApp.bundle/Contents/Resources/payload"
  helper="$payload/highball-env"
  manifest="$payload/highball-engines/$build_id.json"
  [[ -x "$helper" && -f "$manifest" ]] && verify_hash "$helper" "$helper_sha" && verify_hash "$manifest" "$manifest_sha"
}
prepare_steam() {
  if [[ ! -e "$steam" ]]; then
    [[ ! -L "$steam" ]] || fail "Steam 경로에 끊어진 링크가 있습니다."
    download_steam
    mv -n "$scratch/Steam.app" "$steam"
  fi
  valve_app "$steam" || fail "기존 Steam을 덮어쓰지 않았습니다. Valve에서 받은 원본 Steam.app을 응용 프로그램에 넣어 주세요."
  if ! initialized; then
    say "  Steam 업데이트와 본인 계정 로그인을 마친 다음 ⌘Q로 Steam을 종료하세요."
    open "$steam"
    wait_for_user "  Steam을 완전히 종료했다면"
    initialized || fail "Steam 업데이트가 끝나면 다시 실행하세요."
  fi
  if ! integrated; then
    if [[ -L "$client" || -L "$root/Client" || -L "$root" ]]; then
      fail "전용 Steam 경로에 심볼릭 링크가 있습니다. 실제 폴더를 확인하세요."
    fi
    while pgrep -x -u "$UID" steam_osx >/dev/null; do
      wait_for_user "  게임을 저장한 후 Steam을 ⌘Q로 끝내고"
    done
    if [[ ! -e "$client" ]]; then
      mkdir -p "$root/Client"
      ditto "$steam" "$scratch/Client.app"
      valve_app "$scratch/Client.app" || fail "Steam 사본 서명 확인 실패"
      mv -n "$scratch/Client.app" "$client"
    fi
    [[ ! -L "$client" && ! "$client" -ef "$steam" ]] || fail "원본과 분리된 Steam 앱이 필요합니다."
    if ! valve_app "$client"; then
      [[ "$(info "$client" CFBundleIdentifier)" == com.valvesoftware.steam && -f "$client/Contents/MacOS/protonish.dylib" ]] ||
        fail "기존 Client/Steam.app을 확인하세요. 파일을 교체하지 않았습니다."
    fi
  fi
}
prepare_proton() {
  if [[ ! -e "$pi" ]]; then
    [[ ! -L "$pi" ]] || fail "Proton-ish 경로에 끊어진 링크가 있습니다."
    download_proton
    mv -n "$scratch/proton/Proton-ish.app" "$pi"
  fi
  signed_app "$pi" "$domain" || fail "기존 Proton-ish 앱을 확인하세요. 자동 교체하지 않았습니다."
  if integrated && registered; then return 0; fi
  local previous
  previous=$(defaults read "$domain" steamAppPath 2>/dev/null || true)
  if [[ "$previous" != "$client" ]]; then
    if [[ -n "$previous" || -e /Applications/Steam.app/Contents/MacOS/protonish.dylib ]]; then
      fail "다른 Steam에 Proton-ish가 설정되어 있습니다. Proton-ish의 Location을 확인하세요. 기존 연결을 바꾸지 않았습니다."
    fi
    while pgrep -x -u "$UID" NotProtonApp >/dev/null; do
      wait_for_user "  Proton-ish를 ⌘Q로 종료하고"
    done
    defaults write "$domain" steamAppPath -string "$client"
    [[ "$(defaults read "$domain" steamAppPath)" == "$client" ]] || fail "전용 Steam 경로 지정 실패"
  fi
}
prepare_engine() {
  if registered; then say "  이미 등록된 Highball을 사용합니다."; return 0; fi
  if [[ -f "$engine/manifest.json" && -x "$engine/engine/bin/wine" ]] &&
     verify_hash "$engine/engine/bin/wine" "$loader_sha"; then
    say "  이미 받은 Highball을 사용합니다."
    return 0
  fi
  if [[ "$highball" == "$support/Highball" && ! -e "$engine" && -z "${HIGHBALL_HOME:-}" && ! -e "$support/Highball/config.json" ]] && check_helper "$pi"; then
    if (( $+functions[install_from_bundle] )) && [[ -d "$embedded/downloads" ]]; then
      install_from_bundle
      return 0
    fi
    say "  Highball Wine 11 (r29)을 받습니다. D3DMetal 약관에는 자동 동의하지 않습니다."
    if "$helper" install --manifest "$manifest" 2>&1 |
         awk '/^progress / { if ($4+0>0) { x=int($3*10/$4); if (prev!=$2 || part!=x) { printf "  %s %d%%\n",$2,x*10; fflush() }; prev=$2; part=x } next } {print; fflush()}' &&
       verify_hash "$engine/engine/bin/wine" "$loader_sha"; then return 0; fi
  fi
  if (( $+functions[install_from_bundle] )); then fail "기존 Highball 경로와 r29 설치 상태를 확인하세요. 기존 엔진을 보존했습니다.";fi
  say "  기존 설정이나 다른 버전이 감지됐거나 엔진을 받지 못했습니다."
  say "  다음 화면에서 Highball → Download → Download without D3DMetal을 선택하세요."
}
connect_steam() {
  if integrated && registered; then say "  전용 Steam 연결을 확인했습니다."; return 0; fi
  say "  아래 경로가 Proton-ish의 Status → Location에 표시되는지 확인하세요."
  say "  $client"
  say "  ① 경로가 다르면 Install을 누르지 말고 Choose…로 위 사본을 선택하세요."
  say "  ② Install을 누르세요. 이미 설치한 경우 건너뛰세요."
  say "  ③ Highball Wine 11 옆에 Set Up이 보이면 누르세요. 완료되면 자동으로 이어집니다."
  say "  설치 도중 macOS에서 앱 관리 권한을 물을 수 있습니다. 중단은 Control+C입니다."
  open "$pi" || fail "Proton-ish를 직접 연 뒤 위 단계를 마치고 다시 실행하세요."
  local i
  for i in {1..600}; do
    if integrated && registered; then
      sleep 2
      if integrated && registered; then return 0; fi
    fi
    if (( i % 30 == 0 )); then
      if integrated; then say "  Highball 등록 대기 중 · Highball 옆의 Set Up을 확인하세요."
      else say "  Proton-ish 연결 대기 중 · Status의 설치 상태를 확인하세요."; fi
    fi
    sleep 2
  done
  fail "아직 연결되지 않았습니다. Proton-ish의 Status를 확인한 후 같은 명령을 다시 실행하세요."
}
prepare_launcher() {
  if [[ -e "$gamebridge" || -L "$gamebridge" ]]; then
    [[ "$(info "$gamebridge" CFBundleIdentifier)" == local.gamebridge.launcher && ! -L "$gamebridge" ]] ||
      fail "같은 이름의 다른 앱을 교체하지 않았습니다."
    if [[ "$(info "$gamebridge" CFBundleShortVersionString)" == "$version" ]] &&
       signed_app "$gamebridge" local.gamebridge.launcher; then return 0; fi
    case "$(info "$gamebridge" CFBundleShortVersionString)" in
      1.0|1.1.0) ;;
      *) fail "다른 버전이 설치돼 있습니다. 기존 GameBridge를 보존했습니다." ;;
    esac
    while pgrep -x -u "$UID" GameBridge >/dev/null; do wait_for_user "  열려 있는 GameBridge를 ⌘Q로 종료하고"; done
  fi
  download_gb
  local backup=""
  if [[ -d "$gamebridge" ]]; then
    mkdir -p "$root/Backups"
    backup="$root/Backups/GameBridge-$(date +%Y%m%d-%H%M%S)-$$.backup"
    mv "$gamebridge" "$backup"
  fi
  if ! mv -n "$scratch/gb/GameBridge.app" "$gamebridge" || [[ -e "$scratch/gb/GameBridge.app" ]]; then
    if [[ -n "$backup" && ! -e "$gamebridge" ]]; then mv "$backup" "$gamebridge"; fi
    fail "GameBridge 앱 이동 실패"
  fi
}
main() {
  if [[ "$(/usr/bin/uname -s)" != Darwin ]]; then fail "macOS 전용 설치 프로그램입니다."; fi
  if [[ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || true)" != 1 || "$(sw_vers -productVersion | cut -d. -f1)" -lt 15 ]]; then
    fail "Apple Silicon과 macOS 15 이상이 필요합니다."
  fi
  case "${1:-}" in
    --check) check_all; return ;;
    --verify-downloads|'') ;;
    *) fail "지원 옵션은 --check, --verify-downloads입니다." ;;
  esac
  (( EUID != 0 )) || fail "sudo 없이 실행하세요."
  scratch=$(mktemp -d "${TMPDIR:-/tmp}/GameBridge.XXXXXXXX")
  trap cleanup EXIT
  trap 'exit 130' INT TERM HUP
  if [[ "${1:-}" == --verify-downloads ]]; then
    download_steam
    download_proton
    check_helper "$scratch/proton/Proton-ish.app" || fail "Highball 설치 도구 확인 실패"
    download_gb
    say "✓ 배포 파일 검증 완료 · 설치하지 않았습니다."
    return 0
  fi
  say "GameBridge $version · Apple Silicon / Mac용 Steam"
  say "Steam과 전용 사본, Proton-ish, Highball, GameBridge를 준비합니다."
  say "두 Steam 앱은 계정과 게임 폴더를 공유합니다. 게임과 세이브는 설치 대상에 포함되지 않습니다."
  say "Proton-ish 설치 시 Steam의 마이크, 화면 녹화, 손쉬운 사용, 입력 권한이 초기화될 수 있습니다."
  say "계속하려면 Return을 누르세요. 중단하려면 Control+C를 누르세요."
  wait_for_user "설치 시작"
  mkdir -p "$apps" "$root"
  say "[1/5] Rosetta 확인"
  if ! rosetta; then
    /usr/sbin/softwareupdate --install-rosetta </dev/tty || fail "Rosetta 설치를 완료한 후 다시 실행하세요."
    rosetta || fail "Rosetta를 확인할 수 없습니다."
  fi
  say "[2/5] Mac용 Steam과 전용 사본 준비"
  prepare_steam
  say "[3/5] Proton-ish와 Highball 준비"
  prepare_proton
  prepare_engine
  say "[4/5] Steam 연결"
  connect_steam
  say "[5/5] GameBridge 설치"
  prepare_launcher
  check_all || fail "확인 필요 항목을 해결한 뒤 다시 실행하세요."
  say "✓ 설치 완료 · $gamebridge"
  say "  GameBridge에서 Mac용 Steam 열기 → 원하는 게임의 설치를 누르세요."
  say "  게임이 비활성화돼 있다면 Proton-ish에서 Use Highball for all Windows games를 확인하세요."
  open "$gamebridge"
}
script_dir="${0:A:h}"
if [[ "${1:-}" != --load-library ]]; then main "$@"; fi
