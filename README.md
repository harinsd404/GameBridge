# GameBridge

이 맥에 설치한 Windows 게임 실행기입니다. 앱은 `~/Applications/GameBridge.app`에 있고 바탕화면에도 바로가기가 있습니다. 기본 모드에서는 Mac용 Steam이 로그인, 다운로드, 게임 업데이트를 맡고 Proton-ish와 Highball이 Windows 게임을 실행합니다. 기존 Windows용 Steam과 일반 실행 파일용 Wine은 별도 폴더에 유지합니다.

## R.E.P.O.와 PEAK 시작하기

1. **Mac용 Steam 열기**를 누릅니다. GameBridge는 전용 Steam 사본을 열고 기존 맥용 Steam 라이브러리를 사용합니다. Steam이 다시 로그인을 요구하면 Steam Guard 인증이 필요합니다.
2. GameBridge에서 **R.E.P.O.** 또는 **PEAK**의 **설치**를 누릅니다. Steam에서 보유한 게임만 설치할 수 있습니다. 상점은 각 게임의 **…** 메뉴에서 볼 수 있습니다.
3. Steam이 설치 위치를 물으면 맥의 기본 Steam 라이브러리를 사용합니다. 다운로드가 끝나면 GameBridge에서 **플레이**를 누릅니다. 두 게임은 DirectX 11 옵션으로 실행하도록 설정했습니다.

Steam 창에서 설치 요청이 뜨지 않으면 GameBridge로 연 Steam의 라이브러리에서 게임을 검색해 설치합니다. 기본 라이브러리에 설치한 게임은 GameBridge가 목록의 설치 상태를 확인합니다. 다른 드라이브에 설치한 게임은 Steam에서 직접 실행하세요.

## 다른 게임

- **게임 추가 → Steam 게임 추가**에 Steam 상점 주소 또는 숫자 앱 ID를 입력합니다.
- **게임 추가 → Windows 파일 추가**에서 `.exe` 또는 `.msi`를 선택하거나 앱에 끌어 놓습니다. 신뢰할 수 있는 파일만 사용하세요. Wine으로 실행한 프로그램은 맥의 파일에 접근할 수 있습니다.
- 설치 프로그램을 추가한 경우 설치를 마친 뒤 **C 드라이브**에서 게임 실행 파일을 찾아 한 번 더 추가합니다.
- **… → 목록에서 삭제**를 누르면 바로가기만 지워집니다. 게임을 제거하려면 Steam의 관리 메뉴를 사용합니다.

## 실행 방식과 복구

- 톱니바퀴 → **Steam 실행 방식**에서 Mac용 Steam과 Windows용 Steam을 바꿀 수 있습니다. Windows용 Steam은 별도 로그인이 필요합니다. 일반 EXE와 MSI 파일은 어느 모드를 선택해도 기존 Wine으로 엽니다.
- 설치 버튼이 비활성화되면 일반 Steam이 먼저 실행됐는지 확인하세요. 게임을 저장하고 맥용 Steam을 완전히 종료한 뒤 GameBridge에서 **Mac용 Steam 열기**를 누르세요.
- 원본은 `/Applications/Steam.app`, 호환 기능을 추가하는 사본은 `~/Library/Application Support/GameBridge/Client/Steam.app`입니다. 두 앱이 맥용 Steam의 게임 폴더와 사용자 설정을 공유합니다. 한 번에 하나만 실행합니다.
- Steam 업데이트 후 연결이 끊기면 **Proton-ish 열기**에서 Location이 위 사본인지 확인하고 설치 상태를 점검하세요. [프로젝트 안내](https://github.com/MagnusPladsen/Proton-ish/blob/main/docs/using-proton-ish.md)에 따르면 VAC 보안 매치메이킹은 지원하지 않습니다.
- 원래 Steam 환경으로 돌아가려면, 게임을 저장하고 Steam을 완전히 종료한 다음 응용 프로그램 폴더의 원본 Steam을 여세요. 호환 기능을 지우려면 먼저 게임 저장 데이터를 백업하고 Proton-ish의 Location이 전용 사본인지 확인하세요. Steam의 마이크나 입력 권한은 macOS가 다시 요청할 수 있습니다.

## 문제가 생긴 경우

톱니바퀴 메뉴에서 **일반 EXE용 DirectX 11 테스트**를 실행합니다. 이 검사는 일반 파일 실행 환경에서 64비트 그래픽 장치를 생성합니다. 맥용 Steam 게임은 별도 Highball 엔진으로 실행합니다. 개별 게임의 실행, 음성 채팅, 멀티플레이는 별도 확인이 필요합니다. Steam이 응답하지 않으면 게임을 저장하고 종료한 뒤 **Windows용 Steam 종료**를 누르고 다시 엽니다. Mac용 Steam에서 시작한 게임은 해당 게임의 `~/Library/Application Support/Steam/steamapps/compatdata/<앱 ID>/protonish-run.log`를 확인하세요. 일반 파일 실행 기록은 **로그 폴더 열기**의 `GameBridge.log`에 있습니다.

목록은 `~/Library/Application Support/GameBridge/Library.json`에 저장됩니다. 같은 폴더의 `Windows` 안에는 설치한 게임과 로컬 저장 데이터가 있을 수 있습니다. 재설치 전에 필요한 데이터를 백업하세요.

## 구성과 복구

Apple Silicon, Rosetta, [Sikarugir Wine 10.0 revision 8](https://github.com/Sikarugir-App/Engines/releases/tag/v1.0), [Template 1.0.31의 DXMT 및 지원 라이브러리](https://github.com/Sikarugir-App/Template/releases/tag/v1.0), [Windows용 Steam](https://store.steampowered.com/about/)을 사용합니다. GameBridge는 개인용으로 만든 독립 실행기입니다. 설치된 앱만 복사하면 Wine과 Steam은 따라가지 않습니다.

이 맥에서 다시 빌드해야 할 때 프로젝트 폴더에서 아래 명령을 사용합니다. 앱을 빌드할 때만 Xcode와 librsvg의 rsvg-convert가 필요합니다. 첫 번째 명령은 누락된 엔진과 Steam을 설치하고 기존 환경에서는 그래픽을 확인합니다.

```sh
./Setup/prepare.zsh
./build.zsh --install
```

테스트 코드는 실제 Windows용 그래픽 검사 파일을 실행하고, 임시 설치 목록으로 버튼 동작과 Steam 명령을 확인합니다.

```sh
swiftc Sources/Runtime.swift Sources/Library.swift Sources/MacSteam.swift Tests/Checks.swift -o build/checks
./build/checks
```
