# GameBridge

Apple Silicon 맥에서 Windows 게임을 실행하는 한국어 런처입니다. Mac용 Steam에서 게임을 설치하고, **Proton-ish와 Highball**을 통해 실행합니다. R.E.P.O.와 PEAK 바로가기가 기본으로 보이며, 게임은 직접 선택한 것만 다운로드합니다.

**처음 설치한다면 아래 한 블록만 실행하세요.** 설치 프로그램이 필요한 앱을 찾아서 빠진 것만 받습니다. GitHub 계정, Homebrew, Xcode, 별도의 Windows 설치는 필요 없습니다.

[설치 파일과 체크섬](https://github.com/somonox/GameBridge/releases/tag/v1.2.0) · [설치 스크립트 읽기](Setup/prepare.zsh) · [문제 해결](#문제-해결)

## 1. 맥 확인하기

- 왼쪽 위 ** → 이 Mac에 관하여**에서 칩이 Apple M 시리즈이고 macOS가 15 이상인지 확인하세요. Intel Mac은 지원하지 않습니다.
- 인터넷 연결과 게임을 보유한 Steam 계정이 필요합니다. 아직 게임을 보유하지 않았다면 상점에서 먼저 확인하세요. GameBridge는 결제하거나 게임을 제공하지 않습니다.
- 게임을 저장하고 **Steam → Steam 종료**를 누르세요. 창의 빨간 버튼으로만 닫으면 Steam은 계속 실행될 수 있습니다. 기존 GameBridge와 Proton-ish도 ⌘Q로 종료해 주세요.

> [Proton-ish](https://github.com/MagnusPladsen/Proton-ish)는 Mac용 Steam에 Windows 게임 실행 기능을 추가하는 외부 프로그램입니다. 설치 대상은 GameBridge가 만드는 **Steam 앱 사본**입니다. 원본과 사본은 라이브러리와 계정 설정을 공유합니다. Proton-ish가 사본에 서명할 때 Steam의 마이크, 화면 녹화, 손쉬운 사용, 입력 관련 권한이 초기화될 수 있습니다. 필요한 기능을 다시 쓸 때 macOS가 권한을 요청할 수 있어요.

## 2. 한 번에 설치하기

1. **⌘ Command + Space**를 누른 뒤 **터미널**을 입력하고 Return을 누릅니다.
2. 아래 코드 오른쪽 위의 복사 버튼으로 **괄호까지 전부** 복사하세요. 터미널에서 **⌘V**로 붙여 넣고 Return을 누릅니다.
3. `install.command: OK`와 설치 안내가 뜹니다. 내용을 읽고 계속하려면 Return을 한 번 더 누르세요. 설치가 끝날 때까지 터미널을 열어 두세요.

```sh
(
  folder=$(mktemp -d) && cd "$folder" &&
  curl -fL --proto '=https' --proto-redir '=https' -o install.command https://github.com/somonox/GameBridge/releases/download/v1.2.0/install.command &&
  echo '155b8ee1905ae0b03ce15a416cc9f819cd5c3de58ae8daa5b03616ba774413b9  install.command' | shasum -a 256 -c - &&
  /bin/zsh -f ./install.command
)
```

이 명령은 임시 폴더에 설치 스크립트를 받아 SHA-256 값이 일치할 때 실행합니다. `sudo`는 필요 없습니다. 저장소를 이미 내려받았다면 프로젝트 폴더에서 `/bin/zsh -f Setup/prepare.zsh`를 실행해도 됩니다.

| 터미널 단계 | 자동으로 하는 작업 | 직접 확인할 일 |
| --- | --- | --- |
| 1/5 Rosetta | 설치 여부를 확인하고 필요하면 Apple 설치 도구를 엽니다. | 약관이 보이면 직접 읽고 선택하세요. |
| 2/5 Steam | [Mac용 Steam](https://store.steampowered.com/about/?l=koreana)을 찾거나 내려받고 Valve 서명을 확인합니다. 전용 사본을 만듭니다. | Steam이 열리면 업데이트와 로그인을 마치고 ⌘Q로 종료한 뒤 터미널에서 Return을 누르세요. |
| 3/5 Proton-ish와 Highball | [Proton-ish 1.0.87](https://github.com/MagnusPladsen/Proton-ish/releases/tag/v1.0.87)과 함께 제공되는 설치 도구로 Highball Wine 11 엔진을 준비합니다. | 기본 설치는 D3DMetal에 자동 동의하지 않습니다. 별도 Highball 앱은 필요 없습니다. |
| 4/5 Steam 연결 | Proton-ish를 열고 실제 연결과 엔진 등록 여부를 확인합니다. | 아래의 **Install**과 **Set Up**을 확인하세요. |
| 5/5 GameBridge | 앱을 설치하고 7개 항목을 검사한 뒤 GameBridge를 엽니다. | `✓ 설치 완료`가 뜨면 터미널을 닫아도 됩니다. |

### 4/5에서 Proton-ish가 열렸다면

이미 연결된 맥은 이 화면을 건너뜁니다. 처음이라면 다음 순서대로 진행하세요.

1. **Status → Location**을 확인합니다. 경로 끝이 **GameBridge/Client/Steam.app**이어야 합니다. 경로가 다르면 **Choose…**를 누르고 **⇧⌘G**를 누른 뒤 아래 경로를 붙여 넣어 사본을 선택하세요.

   ```text
   ~/Library/Application Support/GameBridge/Client/Steam.app
   ```

2. 사본을 확인한 뒤 **Install**을 한 번 누릅니다. macOS에서 앱 관리 권한을 요청할 수 있습니다. 설치 작업이 끝날 때까지 기다리세요.
3. **Highball (free)** 항목에서 **Highball Wine 11 → Set Up**이 보이면 누릅니다. 이미 준비되었으면 건너뛰세요. 자동 다운로드에 실패해서 **Download…**만 보인다면 **Download without D3DMetal**을 선택하세요.
4. 터미널이 다음 단계로 넘어갑니다. 설치가 완료됐는데 Windows 게임이 비활성화돼 있다면 **Use Highball for all Windows games**를 켜고 Steam을 종료한 다음 GameBridge에서 다시 여세요. 다른 호환 도구를 사용 중이라면 Steam에서 해당 게임의 **속성 → 호환성**으로 들어가 Highball을 개별 선택할 수 있습니다.

[Proton-ish 공식 설치 안내](https://github.com/MagnusPladsen/Proton-ish#set-up) · [게임별 호환 설정](https://github.com/MagnusPladsen/Proton-ish/blob/main/docs/using-proton-ish.md) · [Apple의 Rosetta 안내](https://support.apple.com/ko-kr/102527)

## 3. 첫 게임 실행하기

1. GameBridge 상단에 **Mac용 Steam 열기**가 보이는지 확인하세요. Windows용으로 표시되면 오른쪽 톱니바퀴에서 **Mac용 Steam · Proton-ish**를 선택합니다.
2. **Mac용 Steam 열기**를 누릅니다. Steam이 본인 확인을 요청하면 Steam에서 직접 로그인합니다. GameBridge는 비밀번호나 인증 코드를 요구하지 않습니다.
3. 원하는 게임의 **설치**를 누르고 Steam에서 기본 저장 위치를 선택해 설치를 확정하세요. R.E.P.O.만 하려면 PEAK은 누를 필요가 없습니다.
4. 다운로드가 끝나면 **플레이**를 한 번 누릅니다. R.E.P.O.는 준비 단계와 경과 시간을 표시합니다. 첫 실행에는 전용 Windows 환경을 만들기 때문에 시간이 더 걸립니다.
5. 다른 게임은 **게임 추가 → Steam 게임 추가**에서 Steam 상점 주소나 앱 ID를 입력합니다. **목록에서 삭제**는 바로가기만 지웁니다.

다음에 열 때는 Finder에서 **⇧⌘G**를 누르고 `~/Applications`를 입력한 다음 **GameBridge**를 여세요. Dock에 끌어 놓아도 됩니다.

### 프레임 간격 조절하기

GameBridge 1.2.0부터 앱 상단에서 **성능** 메뉴를 열 수 있습니다. Mac용 Steam에서 같은 버전의 Highball을 쓰는 모든 게임에 다음 실행부터 적용됩니다. Steam에서 직접 실행해도 적용됩니다. 이미 실행 중이라면 게임만 종료하고 다시 여세요.

- **최대 120 FPS**는 120Hz 화면에서, **최대 60 FPS**는 60Hz 화면이나 발열을 줄이고 싶을 때 시도해 보세요. DXMT의 프레임 상한이며 실제 FPS는 게임과 장면에 따라 달라집니다. 해상도와 게임 내 그래픽 설정은 그대로 유지됩니다.
- **MSync 사용**은 Wine의 동기화 방식을 바꿉니다. 게임에 따라 끊김이 늘 수 있습니다. **Metal 성능 표시**로 같은 장면을 비교해 보세요.
- **기본 설정으로 복원**을 누르면 GameBridge가 추가한 설정을 모두 해제합니다. **게임 기본값**은 프레임 상한만 해제합니다.

이 메뉴는 Rosetta용 Highball이 기본 엔진이고 GameBridge가 관리할 수 있는 경우에만 보입니다. Proton-ish에 이미 별도 설정이 있다면 기존 설정을 유지하고 해당 앱에서 조절하세요. 엔진 버전을 바꾸면 성능 설정도 다시 확인하세요.

## 문제 해결

| 보이는 증상 | 확인할 사항 |
| --- | --- |
| 설치가 중간에 멈췄어요 | 터미널이 Return 입력을 기다리는지, 뒤에 Steam이나 Proton-ish 창이 열려 있는지 확인하세요. Control+C로 중단한 뒤 같은 설치 명령을 다시 실행해도 됩니다. |
| macOS에서 앱을 확인할 수 없대요 | GameBridge와 Proton-ish는 Apple 공증을 받지 않았습니다. 출처와 파일을 신뢰하는 경우에만 [Apple의 앱 열기 안내](https://support.apple.com/ko-kr/guide/mac-help/mh40616/mac)를 확인하세요. 파일 검증 실패나 악성 코드 경고가 뜨면 중단하세요. |
| 이미 다른 Steam에 연결돼 있어요 | 기존 연결은 자동 변경하지 않습니다. Proton-ish에서 현재 **Location**을 확인하고, 기존 설정을 유지하려면 설치를 중단하세요. |
| Steam에서 설치나 플레이가 안 돼요 | 일반 Steam이 열려 있다면 ⌘Q로 종료하세요. Proton-ish의 **Status**, **Location**, Highball 등록 상태를 확인하고 GameBridge에서 Steam을 다시 엽니다. |
| 다운로드가 끝났는데 아직 설치 버튼이 보여요 | GameBridge에서 ⌘R을 누릅니다. 외장 드라이브에 설치한 게임은 Steam 라이브러리에서 바로 실행하세요. |
| R.E.P.O. 창이 안 떠요 | **Steam 보기**로 로그인, 클라우드 동기화, 업데이트 창을 확인하세요. M1 Pro 테스트에서 첫 실행은 게임 프로세스 시작까지 약 90초, 재실행은 메뉴까지 약 38초가 걸렸습니다. 환경에 따라 달라집니다. |
| 소리가 안 들어가요 | macOS **시스템 설정 → 개인정보 보호 및 보안 → 마이크**에서 실제 사용하는 앱의 권한을 확인하세요. |
| Steam 업데이트 후 실행되지 않아요 | [Proton-ish 릴리스](https://github.com/MagnusPladsen/Proton-ish/releases)에서 해당 Steam 버전 지원 여부를 확인하세요. 호환 도구와 게임에 따라 실행이나 멀티플레이가 제한됩니다. [VAC 관련 제한](https://github.com/MagnusPladsen/Proton-ish/blob/main/docs/using-proton-ish.md#good-to-know)도 확인하세요. |

설치 상태만 확인하려면 소스 폴더에서 `/bin/zsh -f Setup/prepare.zsh --check`를 실행합니다. R.E.P.O.의 호환 환경 기록은 아래 폴더의 `protonish-run.log`입니다. 공개 이슈에는 계정 정보, 컴퓨터 사용자 이름, 전체 로그를 올리지 마세요.

```text
~/Library/Application Support/Steam/steamapps/compatdata/3241660
```

## 업데이트와 복구

- 1.0 또는 1.1.0에서 업데이트하려면 [맥 확인하기](#1-맥-확인하기)에 따라 앱을 종료한 뒤 [한 번에 설치하기](#2-한-번에-설치하기)의 명령을 다시 실행하세요. 이전 앱은 `~/Library/Application Support/GameBridge/Backups`에 보관됩니다. 설치 프로그램은 같은 버전의 정상 앱을 재사용합니다.
- 기존 Steam으로 돌아가려면 게임과 Steam을 종료하고, 처음 설치한 원본 Steam을 여세요. 원본은 보통 `/Applications/Steam.app`에 있고 통합 설치로 새로 받은 경우 `~/Applications/Steam.app`에 있습니다.
- 성능 설정도 지우려면 먼저 **성능 → 기본 설정으로 복원**을 누르세요. GameBridge 앱만 지우려면 `~/Applications/GameBridge.app`을 휴지통으로 옮기세요. Proton-ish 연결을 해제하려면 게임 저장 파일을 먼저 백업하고 전용 사본 경로를 확인한 뒤 Proton-ish의 복구 기능을 사용하세요. **Steam의 steamapps와 GameBridge의 Windows 폴더에는 게임과 저장 파일이 있을 수 있습니다.**

<details>
<summary>선택 사항 · Windows용 Steam 및 일반 EXE/MSI</summary>

Mac용 Steam으로 레포를 플레이하는 데 이 단계는 필요 없습니다. Windows용 Steam은 별도 로그인과 Steam Guard 인증이 필요할 수 있습니다. 소스 폴더에서 아래 스크립트를 실행하면 [Sikarugir Wine](https://github.com/Sikarugir-App/Engines/releases/tag/v1.0)과 [그래픽 라이브러리](https://github.com/Sikarugir-App/Template/releases/tag/v1.0), Windows용 Steam을 설치하고 DirectX 11을 테스트합니다.

```sh
/bin/zsh -f Setup/prepare-windows.zsh
```

톱니바퀴 메뉴에서 **Windows용 Steam · Wine**을 선택하세요. 일반 파일은 **게임 추가 → Windows 파일 추가**로 등록합니다. Wine에서 실행한 프로그램이 Mac 파일에 접근할 수 있으므로 신뢰하는 설치 파일만 사용하세요.

</details>

<details>
<summary>개발자용 · 직접 빌드와 테스트</summary>

이 저장소의 소스 폴더에서 실행합니다. 빌드에는 Swift 컴파일러, macOS SDK, `iconutil`과 [librsvg](https://formulae.brew.sh/formula/librsvg)의 `rsvg-convert`가 필요합니다. 빌드 명령은 앱만 만듭니다. 실행 환경은 위 통합 설치 절차를 사용합니다.

```sh
./build.zsh
swiftc Sources/Runtime.swift Sources/Library.swift Sources/MacSteam.swift Tests/Checks.swift -o build/checks
./build/checks
/bin/zsh -f Setup/prepare.zsh --verify-downloads
```

마지막 명령은 배포 파일을 임시 폴더에 받아 검사한 뒤 정리합니다. 로컬 빌드로 앱을 교체하려면 GameBridge를 완전히 종료하고 `./build.zsh --install`을 사용하세요.

</details>
