#!/bin/bash
set -euo pipefail

APP_NAME="FreeTypeLess.app"
BUNDLE_ID="io.github.jaydev131130.freetypeless"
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

stop_installed_copy() {
    local pid
    for pid in $(pgrep -u "$(id -u)" -x FreeTypeLess 2>/dev/null); do
        if [ "$(ps -o command= -p "$pid" 2>/dev/null)" = "$TARGET/Contents/MacOS/FreeTypeLess" ]; then
            kill "$pid" 2>/dev/null || true
        fi
    done
}

install_app() {
    [ -d "$INSTALL_DIR" ] && [ -w "$INSTALL_DIR" ] || fail "$INSTALL_DIR 폴더에 쓸 수 없습니다."

    local replacing=0
    if [ -d "$TARGET" ]; then
        replacing=1
        stop_installed_copy
        sleep 1
        rm -rf "$TARGET"
    fi
    ditto "$BUILD_DIR/$APP_NAME" "$TARGET"

    if [ "$replacing" -eq 1 ] && codesign -dv "$TARGET" 2>&1 | grep -q "Signature=adhoc"; then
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
