<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/brand/banner-dark.png">
    <img src="docs/brand/banner.png" alt="FreeTypeLess — Stop typing. Just speak." width="100%">
  </picture>
</h1>

<p align="center">
  <a href="docs/media/FreeTypeLess-launch.mp4">
    <img src="docs/media/launch.gif" width="300" alt="FreeTypeLess launch video: Stop typing. Just speak.">
  </a>
</p>

<h3 align="center">Stop typing. Just speak.</h3>

<p align="center">
  <b>100% Private</b> — runs on your Mac.<br>
  <b>100% Free</b> — no fees, no account.
</p>

<p align="center">
  <a href="docs/media/FreeTypeLess-launch.mp4">소리와 함께 영상 보기</a> ·
  <a href="https://github.com/jaydev131130/FreeTypeLess/releases/latest/download/FreeTypeLess.zip"><b>Mac용 다운로드</b></a> ·
  <a href="docs/usage.md">사용법</a>
</p>

Hold **Fn**, speak, release — your words are typed at the cursor in any Mac app.
Speech is transcribed on your Mac. No account, no subscription, no audio leaves the device.

Fn을 누른 채 말하고 떼면, 어느 앱에서든 커서 위치에 글이 들어가는 Mac용 받아쓰기 앱입니다.
음성 인식은 Mac 안에서 처리되며, 계정도 요금도 없고 음성이 기기 밖으로 나가지 않습니다.

> FreeTypeLess is an independent project. It is not affiliated with, endorsed by, or sponsored by
> Typeless, Cohere, FluidInference or Apple.

## 요구 사항

- Apple Silicon Mac (M1 이상)
- macOS 14 이상 (macOS 26에서만 시험했습니다)
- 마이크 (Mac mini 등은 외부 마이크 필요)
- 첫 실행 때 모델을 내려받을 인터넷 연결 (약 505MB, 한 번만)

## 다운로드

**[FreeTypeLess.zip 내려받기](https://github.com/jaydev131130/FreeTypeLess/releases/latest/download/FreeTypeLess.zip)** (Apple Silicon Mac, macOS 14 이상)

1. 내려받은 `FreeTypeLess.zip`을 더블 클릭해 압축을 풉니다.
2. `FreeTypeLess` 앱을 `응용 프로그램` 폴더로 옮깁니다.
3. 앱을 실행합니다. Apple의 공증을 받은 앱이라 "확인되지 않은 개발자" 경고 없이 열립니다.

실행하면 메뉴 막대에 마이크 아이콘이 생기고 "설정 및 안내" 창이 뜹니다. 아래 [설치](#설치)의 권한 안내 순서대로 진행하면 됩니다.

## 설치

직접 빌드해서 쓰고 싶다면 소스에서 설치할 수 있습니다.
터미널에서 아래 세 줄을 실행하면 빌드해서 `/Applications`에 설치하고 실행합니다.

```bash
git clone https://github.com/jaydev131130/FreeTypeLess.git
cd FreeTypeLess
./scripts/install.sh
```

- 처음 빌드는 몇 분 걸립니다.
- 개발 도구가 없다는 안내가 나오면 `xcode-select --install`로 Command Line Tools를 설치한 뒤 다시 실행하세요. Swift 6.0 이상이 필요합니다 (`swift --version`으로 확인).
- 새 버전으로 올릴 때는 `git pull` 후 `./scripts/install.sh`를 다시 실행합니다. 이때 손쉬운 사용과 마이크 권한을 다시 허용해야 합니다.

설치가 끝나면 메뉴 막대에 마이크 아이콘이 생기고 "설정 및 안내" 창이 뜹니다. 창의 순서대로 진행합니다.

- 마이크 권한 허용
- 모델 다운로드와 준비
- 손쉬운 사용 권한 허용 (Fn 감지와 자동 붙여넣기에 필요)
- **시스템 설정 > 키보드 > "🌐 키를 누를 때"를 "아무것도 안 함"으로 변경**
  (바꾸지 않으면 Fn을 뗄 때 이모지 창이나 입력 소스 전환이 함께 실행됩니다)

## 사용법

- 아무 앱에서 **Fn을 누르고 있는 동안** 말하고, 떼면 글이 들어갑니다.
- 녹음 중이나 변환 중에 **Esc**를 누르면 취소됩니다.
- 메뉴 막대 아이콘 > 설정에서 바꿀 수 있는 것
  - 단축키: Fn, 오른쪽 ⌥, 오른쪽 ⌘, `⌃⌥D`, `⌃⌥R`, `⌥Space`
  - 방식: 누르는 동안 녹음 / 눌러서 시작, 다시 눌러서 끝
  - 언어: 한국어, 영어, 자동 감지
  - 문체: 깔끔하게(군말 제거) / 말한 그대로
- Apple 키보드가 아니면 Fn이 Mac에 전달되지 않을 수 있습니다. 그때는 오른쪽 ⌥나 오른쪽 ⌘를 고르세요.
- 자주 틀리는 단어는 메뉴의 "단어 교정표 열기"에서 규칙을 추가합니다.

```json
{ "replacements": [ { "from": "리드미", "to": "README" } ] }
```

자세한 내용은 [docs/usage.md](docs/usage.md)를 참고하세요.

## 개인정보

- 음성과 받아쓴 글은 Mac 밖으로 나가지 않습니다. 네트워크는 모델 파일을 받을 때만 씁니다 (첫 실행 때, 또는 저장된 모델 파일이 손상돼 다시 받아야 할 때).
- 모델은 고정된 버전만 받고, 불러오기 전에 파일마다 SHA-256을 대조합니다. 맞지 않으면 불러오지 않습니다.
- 음성은 메모리에만 두고 받아쓰기 직후 버립니다. 파일로 저장하지 않습니다.
- 로그에는 상태, 길이, 소요 시간만 남깁니다. 받아쓴 글은 남기지 않습니다.
- 글을 넣을 때 클립보드를 잠시 사용한 뒤 원래 내용으로 되돌립니다. 다만 원래 내용이 10MB를 넘거나 파일 전달 예약(promise)이거나 비밀번호 관리자가 숨김으로 표시한 것이면 되돌리지 않고 클립보드를 비웁니다. 자동으로 붙여넣지 못해 복사만 한 경우에는 받아쓴 글이 클립보드에 남습니다.
- 손쉬운 사용 권한은 단축키 감지와 붙여넣기 키 입력을 보내는 데만 씁니다. 평소에는 수식키(Fn 등)의 눌림 변화만 보고, 단축키를 누르고 있는 동안에만 다른 키가 눌렸는지를 봅니다. 어떤 키인지는 읽거나 저장하지 않습니다.

## 한계

- 말한 내용을 AI가 다시 써 주지 않습니다 (말 바꾼 부분 정리, 서식 지정 없음).
- 말하는 동안 글이 실시간으로 보이지 않습니다. 떼고 나서 한 번에 들어갑니다.
- 지원 언어는 모델이 지원하는 14개이며, 이 앱의 설정에는 한국어·영어·자동 감지만 있습니다.
- 한국어와 영어가 섞인 말에서는 영어 단어가 틀릴 수 있습니다. 단어 교정표로 보완하세요.
- 실기기 시험은 Apple M1, macOS 26에서만 했습니다.

## 개발

Xcode 없이 Command Line Tools(Swift 6.0 이상)만으로 빌드합니다.
Swift 6.2 이상에서는 받아쓰기에 필요한 부분만 빌드하고(`Package@swift-6.2.swift`), 6.0~6.1에서는 라이브러리 전체를 빌드해 시간이 더 걸립니다(`Package.swift`).

```bash
./scripts/build-app.sh          # dist/FreeTypeLess.app 만 만듭니다 (설치하지 않음)
./scripts/install.sh            # 빌드해서 /Applications에 설치하고 실행합니다
```

검사:

```bash
swift run CoreChecks                          # 순수 로직 검사
.build/release/Badasseugi --selftest          # 화면 조정 로직 검사 (가짜 구현 사용)
swift run -c release DictateCLI <음성 파일>    # 실제 모델로 받아쓰기
```

기본은 임시(ad-hoc) 서명이라, 다시 빌드하면 손쉬운 사용·마이크 권한을 다시 줘야 합니다.
권한이 켜진 것처럼 보여도 동작하지 않으면 다음을 실행한 뒤 다시 허용하세요.

```bash
tccutil reset Accessibility io.github.jaydev131130.freetypeless
```

### 구조

| 폴더 | 내용 |
|---|---|
| `Sources/DictationCore` | 상태 전이, 단어 교정, 글 정리, 붙여넣기 판단 (Foundation만 사용) |
| `Sources/DictationEngine` | 모델 다운로드·로딩, 음성을 글로 변환 |
| `Sources/DictationMac` | 마이크 녹음, 단축키 감지, 클립보드·붙여넣기, 권한 |
| `Sources/Badasseugi` | 메뉴 막대, 상태 표시, 설정 및 안내 창 (앱 실행 파일) |
| `Sources/DictateCLI` | 음성 파일을 받아쓰는 명령줄 도구 |
| `Sources/CoreChecks` | 순수 로직 검사 프로그램 |

## 사용한 것

- 음성 인식 모델: [Cohere Transcribe 2.0 Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano), Cohere 제작, Apache 2.0
- Core ML 변환본: [FluidInference/cohere-transcribe-2.0-nano-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml), Apache 2.0
- 실행 라이브러리: [FluidAudio](https://github.com/FluidInference/FluidAudio), Apache 2.0

모델은 앱에 들어 있지 않고, 첫 실행 때 위 Hugging Face 저장소에서 내려받습니다.

## 라이선스

Apache License 2.0. [LICENSE](LICENSE)와 [NOTICE](NOTICE)를 참고하세요.
제3자 라이선스 전문은 [licenses/](licenses/)에 있고, 앱 묶음의 `Contents/Resources`에도 들어 있습니다.

이 소프트웨어는 어떠한 보증도 없이 "있는 그대로" 제공됩니다.

## 후원

FreeTypeLess는 무료이고 앞으로도 무료입니다. 도움이 됐다면 커피 한 잔으로 응원해 주세요.

<p align="center">
  <a href="https://buymeacoffee.com/bluetoto">
    <img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me a Coffee" height="54">
  </a>
</p>
