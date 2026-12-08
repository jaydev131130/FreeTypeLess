#!/bin/bash
# release 빌드 → .app 조립 → 임시(ad-hoc) 서명 → zip
# 사용법: scripts/build-app.sh
set -euo pipefail

PRODUCT="Badasseugi"        # Swift 패키지의 빌드 대상 이름
EXECUTABLE="FreeTypeLess"   # 앱 묶음 안의 실행 파일 이름 (Info.plist의 CFBundleExecutable과 같아야 한다)
APP_NAME="FreeTypeLess.app"
ZIP_NAME="FreeTypeLess.zip"
BUNDLE_ID="local.badasseugi"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# 다른 폴더에 만들려면 DIST_DIR을 준다 (실행 중인 dist의 앱을 건드리지 않고 배포용을 만들 때).
DIST="${DIST_DIR:-$ROOT/dist}"
APP="$DIST/$APP_NAME"

cd "$ROOT"
swift build -c release --product "$PRODUCT"
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP" "$DIST/$ZIP_NAME" "$DIST/Badasseugi.app" "$DIST/Badasseugi.zip" "$DIST/보이스 키보드.app" "$DIST/VoiceKeyboard.zip"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$PRODUCT" "$APP/Contents/MacOS/$EXECUTABLE"
cp "$ROOT/scripts/Info.plist" "$APP/Contents/Info.plist"

# 라이선스 고지를 앱 묶음에 넣는다 (Apache 2.0의 배포 조건).
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE.txt"
cp "$ROOT/NOTICE" "$APP/Contents/Resources/NOTICE.txt"
cp -R "$ROOT/licenses" "$APP/Contents/Resources/licenses"

# 강화 런타임 + 마이크 권한 항목. 번들 ID는 고정한다.
SIGN_ARGS=(--force --options runtime --identifier "$BUNDLE_ID" --entitlements "$ROOT/scripts/entitlements.plist")
SIGNING_NAME="FreeTypeLess Local Signing"
SIGNING_KEYCHAIN="$ROOT/.signing/signing.keychain-db"

# 고정 인증서가 있으면 그것으로 서명한다 (다시 빌드해도 손쉬운 사용·마이크 권한이 유지된다).
# 없거나 쓸 수 없으면 임시(ad-hoc) 서명으로 넘어간다 (빌드할 때마다 권한을 다시 줘야 한다).
sign_with_fixed_identity() {
    local identity
    identity="$(security find-identity 2>/dev/null | grep "\"$SIGNING_NAME\"" | head -1 | awk '{print $2}')"
    [ -n "$identity" ] || return 1
    if [ -f "$SIGNING_KEYCHAIN" ] && [ -f "$ROOT/.signing/keychain-password" ]; then
        security unlock-keychain -p "$(cat "$ROOT/.signing/keychain-password")" "$SIGNING_KEYCHAIN" 2>/dev/null || true
    fi
    codesign "${SIGN_ARGS[@]}" --sign "$identity" "$APP" 2>/dev/null
}

if sign_with_fixed_identity; then
    echo "서명: 고정 인증서 ($SIGNING_NAME)"
else
    codesign "${SIGN_ARGS[@]}" --sign - "$APP"
    echo "서명: 임시(ad-hoc). 다시 빌드하면 권한을 다시 줘야 합니다."
fi
codesign --verify --strict --verbose=2 "$APP"

ditto -c -k --keepParent "$APP" "$DIST/$ZIP_NAME"
shasum -a 256 "$DIST/$ZIP_NAME"
echo "완료: $APP"
