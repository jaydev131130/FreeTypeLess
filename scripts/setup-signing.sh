#!/bin/bash
# 고정 서명용 자체 서명 인증서를 전용 키체인에 만든다 (한 번만 실행).
# 임시(ad-hoc) 서명은 빌드할 때마다 해시가 바뀌어 손쉬운 사용·마이크 권한이 풀린다.
# 같은 인증서로 서명하면 macOS가 같은 앱으로 보고 권한을 유지한다.
# 로그인 키체인과 시스템 신뢰 설정은 건드리지 않는다. 되돌리려면 .signing 폴더를 지우면 된다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.signing"
KEYCHAIN="$DIR/signing.keychain-db"
PASSWORD_FILE="$DIR/keychain-password"
COMMON_NAME="FreeTypeLess Local Signing"
VALID_DAYS=3650

if [ -f "$KEYCHAIN" ] && [ -f "$PASSWORD_FILE" ]; then
    echo "이미 있음: $KEYCHAIN"
    exit 0
fi

umask 077
mkdir -p "$DIR"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

openssl rand -hex 24 > "$PASSWORD_FILE"
PASSWORD="$(cat "$PASSWORD_FILE")"
P12_PASSWORD="$(openssl rand -hex 12)"

cat > "$WORK/cert.conf" <<CONF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $COMMON_NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CONF

openssl req -x509 -newkey rsa:2048 -nodes -days "$VALID_DAYS" \
    -keyout "$WORK/key.pem" -out "$WORK/cert.pem" -config "$WORK/cert.conf" 2>/dev/null
openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$COMMON_NAME" -out "$WORK/identity.p12" -passout "pass:$P12_PASSWORD"

security create-keychain -p "$PASSWORD" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"          # 자동 잠금 끔
security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
security import "$WORK/identity.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASSWORD" "$KEYCHAIN" >/dev/null

security find-identity "$KEYCHAIN" | grep -q "$COMMON_NAME" || { echo "인증서를 키체인에 넣지 못했습니다" >&2; exit 1; }

echo "만듦: $KEYCHAIN"
echo "codesign이 이 인증서를 찾으려면 키체인 검색 목록에 한 번 추가해야 합니다 (직접 실행):"
echo "  security list-keychains -d user -s \$(security list-keychains -d user | sed 's/\"//g') \"$KEYCHAIN\""
