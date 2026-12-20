<p align="center">
  <img src="icon.png" width="180" alt="ContinuityCapture icon">
</p>

<h1 align="center">ContinuityCapture</h1>

<p align="center">
  아이폰/아이패드 <b>Continuity Camera</b>를 단축키로 실행해 사진·스캔을 폴더에 바로 저장.<br>
  <i>Preview 창 없음 · iCloud 딜레이 없음 · 상주 프로세스 없음 · UI 스크립팅 없음</i>
</p>

<p align="center"><a href="README.md">English</a></p>

---

아이폰/아이패드 Continuity Camera(사진 찍기·문서 스캔)를 단축키 한 번으로
실행하고, 결과물을 **Preview를 거치지 않고 바로 파일로 저장**하는 초소형
네이티브 헬퍼 앱. 전송은 AWDL(AirDrop과 같은 기기 간 직결 Wi-Fi)로 이뤄져
iCloud 딜레이가 없다.

- 사진 → `IMG_yyyyMMdd_HHmmss.jpg`, 스캔 → `Scan_yyyyMMdd_HHmmss.pdf`
  (여러 장 = PDF 한 개) — 기본 저장 위치는 **macOS 스크린샷 폴더**
  (`com.apple.screencapture location`, 없으면 `~/Desktop`)이고 재빌드 없이
  변경 가능(아래 참고)
- 저장과 동시에 **클립보드에도 복사** — 촬영 직후 ⌘V로 카톡/메모/슬랙에는
  이미지·파일로, Finder에는 파일로 바로 붙여넣기 가능 (파일 참조 + 원본
  데이터를 한 항목에 담음)
- **핫키를 누른 앱에 자동 붙여넣기**: AI 앱·브라우저(Claude, ChatGPT, Codex,
  Gemini, Safari, Chrome)에는 이미지를 ⌘V로, 터미널·IDE(Ghostty, Terminal,
  iTerm2, VS Code, Cursor…)에는 이스케이프된 **파일 경로**를 — Claude Code
  같은 CLI 에이전트가 원하는 형태 그대로. 모르는 앱이면 클립보드까지만(키
  입력 주입 안 함). [AIShot](https://github.com/techjuicelab/aishot)과 동일한
  동작이며 `--no-paste`로 끌 수 있음.
- 상주 프로세스 없음: 호출 순간에만 실행, 저장/취소/타임아웃 시 즉시 종료
- 캡처 자체에는 권한 불필요(카메라·마이크·UI 스크립팅 없음, iCloud 불필요).
  선택 기능인 자동 붙여넣기는 손쉬운 사용 권한을 1회 요청하고, Desktop·
  Documents·iCloud Drive 등 보호 폴더 저장 시 파일 접근 프롬프트가 한 번 뜰
  수 있음 — 둘 다 거부해도 나머지는 정상 동작
- 저장 성공 시 "Glass" 사운드, 기기를 못 찾으면 "Basso" 사운드

## 설치

**A. 빌드된 앱 사용** — [Releases](https://github.com/techjuicelab/continuity-capture/releases)에서
`ContinuityCapture-<버전>.zip`(예: `ContinuityCapture-1.8.zip`)을 받아 `/Applications`에 풀기. 유니버설
(Apple Silicon+Intel), macOS 14+ (헤드리스 트리거는 macOS 26에서 검증됨;
14/15에서는 먼저 `--self-test`로 로그를 확인할 것). 브라우저로 내려받으면
격리 속성이 붙는데 앱이 Apple Developer ID가 아닌 로컬 인증서로 서명되어 있고 공증도 안 되어 있어서, macOS 14에서는 우클릭 → 열기 1회,
**macOS 15+에서는** 실행 시도 후 시스템 설정 → 개인정보 보호 및 보안 →
**"그래도 열기"**를 누르거나 다음 한 줄로 해제:

```sh
xattr -d com.apple.quarantine /Applications/ContinuityCapture.app
```

참고: 인자 없이 실행하면 곧바로 **사진 캡처가 시작**된다(창 없음) — 아이폰
카메라가 열리면 정상, "Basso" 경고음이면 근처에 기기가 없는 것(요구 조건
참고, 로그: `/tmp/continuitycapture.log`). 이 첫 실행이 LaunchServices에
앱 이름을 등록해 아래의 `open -na ContinuityCapture` 명령이 동작하게 된다.
B 방식은 이 과정이 자동이다.

**B. 소스에서 빌드** — Command Line Tools 필요:

```sh
git clone https://github.com/techjuicelab/continuity-capture.git
cd continuity-capture && ./build.sh   # 빌드 → 서명 → /Applications 설치
```

어느 폴더에 클론해도, 사용자명이 무엇이든 상관없다 — 단축어는 앱을 경로가
아닌 LaunchServices 이름으로 찾는다. `build.sh`는
[Sparkle](https://sparkle-project.org) 2.9.5 업데이트 프레임워크도 내려받는다(고정된
SHA-256으로 검증, 오프라인이면 업데이트 기능 없이 빌드). `/Applications`에 쓸 수 없으면
`~/Applications`에 설치한다(`CC_INSTALL_DIR`로 지정 가능).

## 사용법

```sh
open -na ContinuityCapture --args photo
open -na ContinuityCapture --args scan
```

| 플래그 | 설명 | 기본값 |
|---|---|---|
| `photo` / `scan` | 사진 찍기 / 문서 스캔 | `photo` |
| `--out DIR` | 저장 폴더 | 스크린샷 폴더 → `~/Desktop` |
| `--device HINT` | 선호 기기 이름 일부 (없으면 첫 기기로 폴백) | `iPhone` |
| `--timeout SEC` | 캡처 대기 시간 | `300` |
| `--no-clipboard` | 폴더에만 저장하고 클립보드는 건드리지 않음 | 꺼짐 |
| `--no-paste` | 클립보드까지만, ⌘V 자동 입력 안 함 | 꺼짐 |
| `--mode auto\|path\|image` | 붙여넣기 형태 강제 (경로 텍스트 vs 이미지) | `auto` |
| `--self-test` | 기기 목록만 출력하고 종료 (실행 안 함) | — |
| `--check-updates` | 지금 새 버전 확인 (캡처 안 함) | — |

자동 붙여넣기에는 **손쉬운 사용 권한**이 1회 필요하다(시스템 설정 → 개인정보
보호 및 보안 → 손쉬운 사용 → ContinuityCapture). 허용 전에는 프롬프트를 한 번
띄우고 클립보드까지만 동작한다. 붙여넣기 대상 앱은 재빌드 없이 추가 가능:

```sh
defaults write com.techjuicelab.continuitycapture extraPathApps  -array-add "com.example.terminal"
defaults write com.techjuicelab.continuitycapture extraImageApps -array-add "com.example.chatapp"
```

저장 폴더를 재빌드 없이 영구 지정 (우선순위: `--out` 플래그 > 이 설정 >
스크린샷 폴더 > `~/Desktop`):

```sh
defaults write com.techjuicelab.continuitycapture outDir "~/Documents/Scans"
```

로그: `/tmp/continuitycapture.log`

업데이트는 [Sparkle](https://sparkle-project.org)로 받는다. 하루 한 번 캡처 실행 중에
이 저장소의 `appcast.xml`을 확인하고, 새 버전을 백그라운드에서 내려받아 앱이 끝난 뒤
조용히 설치한다(다시 실행하지 않음). `--check-updates`로 직접 확인할 수도 있다.

## 단축키 연결

어떤 런처를 쓰든 결국 같은 `open -na ContinuityCapture` 명령을 실행하므로,
전체 지연의 대부분은 Continuity Camera 자체의 기기 협상(~1–2초)이고 런처
차이는 거의 없다.

### Alfred (가장 빠름 — 유료 Powerpack 필요)

Powerpack이 없으면 아래의 단축어 앱이나 Raycast를 사용.

빌드된 워크플로가 [`alfred/ContinuityCapture.alfredworkflow`](alfred/ContinuityCapture.alfredworkflow)에 있다.

1. `.alfredworkflow` 파일을 **더블클릭 → Import**.
2. Alfred는 충돌 방지를 위해 가져올 때 핫키를 비워둔다. 위쪽 **Hotkey** 노드를
   더블클릭 → 입력란 클릭 → 원하는 조합(예: **⌥⌘P**)을 실제로 누른다. 스캔도
   쓰려면 아래 Hotkey 노드에 **⌥⌘S** 등을 지정.
3. 끝. 어느 앱에서든 핫키를 누르면 아이폰 카메라가 열린다.

핫키 없이 바로 써보려면: Alfred 바를 열고 `photo`(또는 `scan`)를 타이핑하면
키워드 트리거로 실행된다.

### 단축어(Shortcuts) 앱

`shortcuts/`의 `iPhone Photo`·`iPhone Scan`을 더블클릭해 가져오고, 단축어 앱
설정 → 고급 → **"스크립트 실행 허용"**을 켠 뒤(1회), 각 단축어 상세(ⓘ)에서
키보드 단축키를 지정한다. Spotlight/Siri에서 이름으로도 실행된다. (단축어
런타임을 거쳐 Alfred보다 키 입력~실행 지연이 약간 크다.)

### Karabiner-Elements

[Karabiner-Elements](https://karabiner-elements.pqrs.org)를 이미 쓴다면 준비된
규칙을 명령 두 줄로 설치:

```sh
mkdir -p ~/.config/karabiner/assets/complex_modifications
cp karabiner/continuitycapture.json ~/.config/karabiner/assets/complex_modifications/
```

그다음 Karabiner-Elements → Complex Modifications → **Add predefined rule**에서
"iPhone Photo"(<kbd>⌥⌘P</kbd>)를, 원하면 "iPhone Scan"(<kbd>⌥⌘S</kbd>)도
활성화. HID 레벨에서 키를 잡으므로 런처가 안 떠 있어도 동작한다.

### Raycast / 기타

*Run Shell Script* 명령에 `open -na ContinuityCapture --args photo`를 넣으면 된다.

## 동작 원리

Apple 공식 API인 `NSMenuItem.importFromDeviceIdentifier` 매직 메뉴 항목을 앱
메인 메뉴에 넣으면 시스템이 기기별 하위 메뉴를 붙여준다. macOS 26 기준, 메뉴를
화면에 표시하지 않아도 `submenu.update()` 호출만으로 목록이 채워지며
(`SidecarMenuController`가 target), `performActionForItem`으로 헤드리스 발화가
가능하다. 캡처 결과는 숨겨진 NSTextView에 첨부로 도착 → 파일로 추출 저장
(JPEG 원본 유지, HEIC은 JPEG 변환, 스캔은 PDF).

참고(macOS 26 실측): 컨텍스트 메뉴 자동 주입(`allowsContextMenuPlugIns`) 경로는
서드파티 앱에 동작하지 않고, App Shortcuts(NSUserKeyEquivalents) 단축키는 이
항목들이 메뉴가 열릴 때 lazy 생성되어 발화하지 않는다. 요구 조건은 Continuity
Camera 표준과 동일: 두 기기 같은 Apple ID, Bluetooth+Wi-Fi 켬, iPhone 잠금 해제.

## 라이선스

[MIT](LICENSE)
