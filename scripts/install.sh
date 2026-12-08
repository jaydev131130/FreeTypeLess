#!/bin/bash
# 이 Mac에서 직접 빌드해 설치한다. 직접 빌드한 앱에는 "인터넷에서 받은 파일" 표시가 없어
# "Apple could not verify ..." 경고가 뜨지 않는다.
#
# 사용법:  ./scripts/install.sh
# 환경 변수:
#   INSTALL_DIR  설치할 폴더 (기본 /Applications)
#   NO_LAUNCH=1  설치 후 실행하지 않음
set -euo pipefail

APP_NAME="FreeTypeLess.app"
BUNDLE_ID="local.badasseugi"
MIN_SWIFT_MAJOR=6
MIN_SWIFT_MINOR=0
MIN_MACOS_MAJOR=14

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
TARGET="$INSTALL_DIR/$APP_NAME"

fail() {
    echo "오류: $1" >&2
    exit 1
}

check_requirements() {
    [ "$(uname -m)" = "arm64" ] || fail "Apple Silicon Mac(M1 이상)에서만 동작합니다."

    local macos_major
    macos_major="$(sw_vers -productVersion | cut -d. -f1)"
    [ "$macos_major" -ge "$MIN_MACOS_MAJOR" ] || fail "macOS $MIN_MACOS_MAJOR 이상이 필요합니다."

    if ! xcode-select -p >/dev/null 2>&1 || ! command -v swift >/dev/null 2>&1; then
        fail "개발 도구가 없습니다. 먼저 'xcode-select --install'을 실행해 설치한 뒤 다시 시도하세요."
    fi

    local version major minor
    version="$(swift --version 2>&1 | grep -o 'Swift version [0-9]*\.[0-9]*' | head -1 | awk '{print $3}')"
    major="${version%%.*}"
    minor="${version##*.}"
    if [ -z "$version" ] || [ "$major" -lt "$MIN_SWIFT_MAJOR" ] \
        || { [ "$major" -eq "$MIN_SWIFT_MAJOR" ] && [ "$minor" -lt "$MIN_SWIFT_MINOR" ]; }; then
        fail "Swift $MIN_SWIFT_MAJOR.$MIN_SWIFT_MINOR 이상이 필요합니다 (지금: ${version:-알 수 없음}). '소프트웨어 업데이트'에서 Command Line Tools를 최신으로 올려 주세요."
    fi
}

build() {
    BUILD_DIR="$(mktemp -d)"
    trap 'rm -rf "$BUILD_DIR"' EXIT
    echo "빌드 중입니다. 처음에는 몇 분 걸립니다..."
    DIST_DIR="$BUILD_DIR" "$ROOT/scripts/build-app.sh"
}

install_app() {
    [ -d "$INSTALL_DIR" ] && [ -w "$INSTALL_DIR" ] || fail "$INSTALL_DIR 폴더에 쓸 수 없습니다."

    local replacing=0
    if [ -d "$TARGET" ]; then
        replacing=1
        # 설치된 사본이 실행 중이면 끈다 (다른 위치의 사본은 건드리지 않는다).
        pkill -f "$TARGET/Contents/MacOS/" 2>/dev/null || true
        sleep 1
        rm -rf "$TARGET"
    fi
    ditto "$BUILD_DIR/$APP_NAME" "$TARGET"

    if [ "$replacing" -eq 1 ]; then
        # 임시 서명은 빌드마다 달라져, 이전 빌드에 준 권한이 켜진 것처럼 보여도 동작하지 않는다.
        # 낡은 기록을 지워 다시 깨끗하게 허용할 수 있게 한다.
        tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
        tccutil reset Microphone "$BUNDLE_ID" >/dev/null 2>&1 || true
        echo "이전 설치를 교체했습니다. 손쉬운 사용과 마이크 권한을 다시 허용해 주세요."
    fi
    echo "설치됨: $TARGET"
}

launch() {
    [ "${NO_LAUNCH:-0}" = "1" ] && return 0
    open "$TARGET"
    echo "실행했습니다. 메뉴 막대의 마이크 아이콘과 '설정 및 안내' 창을 확인하세요."
}

check_requirements
build
install_app
launch
