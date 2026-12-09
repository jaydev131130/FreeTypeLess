#!/bin/bash
# 다른 Mac에서 경고 없이 열리는 배포용 앱을 만든다: Developer ID 서명 → Apple 공증 → 공증 결과 첨부.
#
# 준비물 (한 번만):
#   1. Apple Developer Program 가입 계정의 "Developer ID Application" 인증서를 이 Mac의 키체인에 설치
#   2. 공증용 자격 증명 저장:
#        xcrun notarytool store-credentials freetypeless-notary \
#            --apple-id <Apple ID> --team-id <팀 ID> --password <앱 암호>
#      (앱 암호는 account.apple.com > 로그인 및 보안 > 앱 암호에서 만든다)
#
# 사용법:
#   SIGN_IDENTITY="Developer ID Application: 이름 (팀ID)" ./scripts/release.sh
# 환경 변수:
#   NOTARY_PROFILE  notarytool에 저장한 자격 증명 이름 (기본 freetypeless-notary)
set -euo pipefail

APP_NAME="FreeTypeLess.app"
ZIP_NAME="FreeTypeLess.zip"
NOTARY_PROFILE="${NOTARY_PROFILE:-freetypeless-notary}"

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
# 개인 키가 함께 있는 인증서인지만 확인한다. 유효성은 codesign과 공증이 판정한다
# (-v 는 중간 인증서가 키체인에 없으면 유효한 인증서도 빼 버린다).
security find-identity -p codesigning | grep -q "\"$SIGN_IDENTITY\"" \
    || fail "키체인에서 개인 키가 있는 인증서를 찾지 못했습니다: $SIGN_IDENTITY"

rm -rf "$OUT"
mkdir -p "$OUT"
SIGN_IDENTITY="$SIGN_IDENTITY" DIST_DIR="$OUT" "$ROOT/scripts/build-app.sh"

echo "공증을 요청합니다. 몇 분 걸릴 수 있습니다..."
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait

# 공증 결과를 앱에 붙여, 인터넷 연결 없이도 확인되게 한다. 붙인 뒤 다시 묶는다.
xcrun stapler staple "$APP"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

spctl --assess --type execute --verbose=2 "$APP"
shasum -a 256 "$ZIP"
echo "완료: $ZIP"
