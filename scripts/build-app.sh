#!/bin/bash
set -euo pipefail

PRODUCT="Badasseugi"
EXECUTABLE="FreeTypeLess"   # Info.plist의 CFBundleExecutable과 같아야 한다
APP_NAME="FreeTypeLess.app"
BUNDLE_ID="io.github.jaydev131130.freetypeless"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST_DIR:-$ROOT/dist}"
APP="$DIST/$APP_NAME"

cd "$ROOT"
swift build -c release --product "$PRODUCT"
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$PRODUCT" "$APP/Contents/MacOS/$EXECUTABLE"
cp "$ROOT/scripts/Info.plist" "$APP/Contents/Info.plist"

cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE.txt"
cp "$ROOT/NOTICE" "$APP/Contents/Resources/NOTICE.txt"
cp -R "$ROOT/licenses" "$APP/Contents/Resources/licenses"

SIGN_ARGS=(--force --options runtime --identifier "$BUNDLE_ID" --entitlements "$ROOT/scripts/entitlements.plist")
if [ -n "${SIGN_IDENTITY:-}" ]; then
    codesign "${SIGN_ARGS[@]}" --timestamp --sign "$SIGN_IDENTITY" "$APP"
    echo "서명: $SIGN_IDENTITY"
else
    codesign "${SIGN_ARGS[@]}" --sign - "$APP"
    echo "서명: 임시(ad-hoc). 다시 빌드하면 권한을 다시 줘야 합니다."
fi
codesign --verify --strict --verbose=2 "$APP"

echo "완료: $APP"
