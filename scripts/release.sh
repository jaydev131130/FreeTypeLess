#!/bin/bash
set -euo pipefail

APP_NAME="FreeTypeLess.app"
ZIP_NAME="FreeTypeLess.zip"
NOTARY_PROFILE="${NOTARY_PROFILE:-freetypeless-notary}"
NOTARY_KEYCHAIN="${NOTARY_KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/release"
APP="$OUT/$APP_NAME"
ZIP="$OUT/$ZIP_NAME"

fail() {
    echo "오류: $1" >&2
    exit 1
}

[ -n "${SIGN_IDENTITY:-}" ] || fail "SIGN_IDENTITY를 지정하세요. 예: SIGN_IDENTITY=\"Developer ID Application: 이름 (팀ID)\""
case "$SIGN_IDENTITY" in
    "Developer ID Application:"*) ;;
    *) fail "배포용 서명에는 'Developer ID Application' 인증서가 필요합니다 (지금: $SIGN_IDENTITY)." ;;
esac
# -v 를 붙이면 중간 인증서가 키체인에 없을 때 유효한 인증서도 빠진다.
security find-identity -p codesigning | grep -q "\"$SIGN_IDENTITY\"" \
    || fail "키체인에서 개인 키가 있는 인증서를 찾지 못했습니다: $SIGN_IDENTITY"

swift package describe 2>/dev/null | grep -q '^Tools version: 6\.[2-9]' \
    || fail "배포용 빌드는 Swift 6.2 이상에서만 만듭니다 (받아쓰기 전용 설정으로 빌드하기 위해)."

rm -rf "$OUT"
mkdir -p "$OUT"
SIGN_IDENTITY="$SIGN_IDENTITY" DIST_DIR="$OUT" "$ROOT/scripts/build-app.sh"

echo "공증을 요청합니다. 몇 분 걸릴 수 있습니다..."
ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --keychain "$NOTARY_KEYCHAIN" --wait

xcrun stapler staple "$APP"
rm -f "$ZIP"
ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"

"$ROOT/scripts/security-check.sh" --artifact "$ZIP"
shasum -a 256 "$ZIP"
echo "완료: $ZIP"
