#!/bin/bash
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ARTIFACT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --artifact) [ $# -ge 2 ] || { echo "usage: $0 [--artifact <FreeTypeLess.zip>]" >&2; exit 2; }; ARTIFACT="$2"; shift 2 ;;
        *) echo "usage: $0 [--artifact <FreeTypeLess.zip>]" >&2; exit 2 ;;
    esac
done

FAILURES=0
CHECKS=0

pass() { CHECKS=$((CHECKS + 1)); printf 'PASS  %s\n' "$1"; }
fail() { CHECKS=$((CHECKS + 1)); FAILURES=$((FAILURES + 1)); printf 'FAIL  %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | head -8 | sed 's/^/        /'; return 0; }
skip() { printf 'SKIP  %s\n' "$1"; }

expect_empty() {
    local name="$1" output="$2"
    if [ -z "$output" ]; then pass "$name"; else fail "$name" "$output"; fi
}

FORBIDDEN_FILES='\.(cer|crt|p12|pfx|pem|key|p8|certSigningRequest|keychain|keychain-db|mobileprovision|provisionprofile|zip|dmg|pkg)$|(^|/)\.env($|\.)|(^|/)\.netrc$|(^|/)\.signing/|(^|/)(dist|release)/|keychain-password'
SECRET_PATTERNS='-----BEGIN [A-Z ]*PRIVATE KEY-----|-----BEGIN CERTIFICATE-----|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|hf_[A-Za-z0-9]{30,}|sk-[A-Za-z0-9_-]{30,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|(^|[^a-z])[a-z]{4}-[a-z]{4}-[a-z]{4}-[a-z]{4}([^a-z]|$)'
PERSONAL_PATTERNS='/Users/[A-Za-z0-9._-]+|/home/[A-Za-z0-9._-]+|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}|Developer ID Application: [A-Z][a-z]+ [A-Z][a-z]+ \([A-Z0-9]{10}\)'
PERSONAL_ALLOW='noreply@|@users\.noreply\.github\.com|example\.(com|org)|git@github\.com|@apps-in-toss|@granite-js|@litert-lm|Package@swift'
BANNED_SOURCE='Process\(\)|NSTask|dlopen\(|NSAppleScript|(^|[^.a-zA-Z])system\(|popen\(|URLSession|http://'
DENYLIST_FILE="$ROOT/.security-denylist"

tracked() { git ls-files -z -- . ':!licenses' ':!scripts/security-check.sh'; }

repo_checks() {
    expect_empty "추적 중인 파일에 인증서·키·빌드 결과물 없음" "$(git ls-files | grep -E "$FORBIDDEN_FILES")"
    expect_empty "과거 커밋에도 인증서·키·빌드 결과물 없음" "$(git log --all --name-only --format= | sort -u | grep -E "$FORBIDDEN_FILES")"
    expect_empty "추적 중인 파일에 비밀 값 형식 없음" "$(tracked | xargs -0 grep -nIE -e "$SECRET_PATTERNS" 2>/dev/null)"
    expect_empty "과거 커밋에도 비밀 값 형식 없음" "$(git log --all -p --no-color -- . ':!licenses' ':!scripts/security-check.sh' | grep -nE -e "$SECRET_PATTERNS")"
    expect_empty "추적 중인 파일에 개인 경로·이메일·서명자 이름 없음" "$(tracked | xargs -0 grep -nIE -e "$PERSONAL_PATTERNS" 2>/dev/null | grep -vE "$PERSONAL_ALLOW")"
    expect_empty "과거 커밋에도 개인 경로·이메일·서명자 이름 없음" "$(git log --all -p --no-color -- . ':!licenses' ':!scripts/security-check.sh' | grep -E '^[+-]' | grep -nE -e "$PERSONAL_PATTERNS" | grep -vE "$PERSONAL_ALLOW")"

    if [ -f "$DENYLIST_FILE" ]; then
        expect_empty "개인 금지어 목록의 단어가 추적 파일에 없음" "$(tracked | xargs -0 grep -nIiF -f "$DENYLIST_FILE" 2>/dev/null)"
        expect_empty "개인 금지어 목록의 단어가 과거 커밋에 없음" "$(git log --all -p --no-color | grep -niF -f "$DENYLIST_FILE")"
        expect_empty "개인 금지어 목록 자체가 추적되지 않음" "$(git ls-files | grep -F '.security-denylist')"
    else
        skip "개인 금지어 목록(.security-denylist)이 없어 해당 검사를 건너뜀"
    fi

    local ignored_ok=1
    for path in .signing/x release/x dist/x .build/x a.p12 a.pem a.cer a.key a.p8 a.keychain-db .env .security-denylist a.zip; do
        git check-ignore -q "$path" || { ignored_ok=0; fail ".gitignore가 $path 를 막음"; }
    done
    [ "$ignored_ok" -eq 1 ] && pass ".gitignore가 서명 자료·자격 증명·빌드 결과물을 막음"

    local pins
    pins="$(grep -hoE 'revision: "[^"]*"' Package.swift 'Package@swift-6.2.swift' | sort -u)"
    if [ "$(printf '%s\n' "$pins" | wc -l | tr -d ' ')" = "1" ] && printf '%s' "$pins" | grep -qE 'revision: "[0-9a-f]{40}"'; then
        pass "의존성이 두 설정 파일에서 같은 40자리 커밋 해시로 고정됨"
    else
        fail "의존성이 두 설정 파일에서 같은 40자리 커밋 해시로 고정됨" "$pins"
    fi
    local pinned resolved
    pinned="$(printf '%s' "$pins" | grep -oE '[0-9a-f]{40}')"
    resolved="$(grep -oE '"revision" *: *"[0-9a-f]{40}"' Package.resolved | grep -oE '[0-9a-f]{40}')"
    if [ -n "$pinned" ] && [ "$pinned" = "$resolved" ] && ! grep -qE '"branch"' Package.resolved; then
        pass "Package.resolved가 같은 커밋을 가리키고 branch 항목이 없음"
    else
        fail "Package.resolved가 같은 커밋을 가리키고 branch 항목이 없음" "pinned=$pinned resolved=$resolved"
    fi
    if grep -q 'traits: \[\]' 'Package@swift-6.2.swift' && ! grep -q 'traits:' Package.swift; then
        pass "Swift 6.2용 설정만 받아쓰기 전용(traits: [])으로 빌드함"
    else
        fail "Swift 6.2용 설정만 받아쓰기 전용(traits: [])으로 빌드함"
    fi
    if grep -q 'hasOnlyListedFiles' Sources/DictationEngine/ModelManifest.swift; then
        pass "모델 폴더에 목록에 없는 파일이 있으면 검증에 실패함"
    else
        fail "모델 폴더에 목록에 없는 파일이 있으면 검증에 실패함"
    fi
    expect_empty "의존성 주소가 https 임" "$(grep -hE '\.package\(url:' Package.swift 'Package@swift-6.2.swift' | grep -v 'url: "https://')"

    local manifest="Sources/DictationEngine/ModelManifest.swift"
    if grep -qE 'static let revision = "[0-9a-f]{40}"' "$manifest" \
        && [ "$(grep -cE 'Entry\(path: "[^"]+", size: [0-9]+, sha256: "[0-9a-f]{64}"\)' "$manifest")" -ge 3 ] \
        && [ "$(grep -c 'Entry(path:' "$manifest")" = "$(grep -cE 'sha256: "[0-9a-f]{64}"' "$manifest")" ]; then
        pass "모델이 40자리 커밋으로 고정되고 모든 파일에 SHA-256이 있음"
    else
        fail "모델이 40자리 커밋으로 고정되고 모든 파일에 SHA-256이 있음"
    fi
    if grep -q 'ModelManifest.isIntact' Sources/DictationEngine/ModelHolder.swift; then
        pass "모델을 불러오기 전에 무결성을 검사함"
    else
        fail "모델을 불러오기 전에 무결성을 검사함"
    fi

    expect_empty "앱 소스에 셸 실행·동적 로딩·직접 네트워크 호출·http 주소 없음" "$(grep -rnE -e "$BANNED_SOURCE" Sources)"
    expect_empty "붙여넣기 코드가 Return·Enter 키를 보내지 않음" "$(grep -rnE 'kVK_Return|kVK_ANSI_KeypadEnter|virtualKey: *(36|76)[^0-9]' Sources)"
    expect_empty "로그에 받아쓴 글을 넣지 않음" "$(grep -rnE 'Log\.(info|notice|error)\(.*\\\((text|request\.text|result\.text|output\.text|transcript)\)' Sources)"
    expect_empty "앱 소스에 print 호출 없음 (명령줄 도구와 검사 코드 제외)" "$(grep -rnE '(^|[^a-zA-Z.])print\(' Sources/DictationCore Sources/DictationEngine Sources/DictationMac Sources/Badasseugi | grep -vE 'SelfTest|Checks\.swift')"

    local keys
    keys="$(/usr/libexec/PlistBuddy -c Print scripts/entitlements.plist 2>/dev/null | grep -oE 'com\.apple\.[A-Za-z0-9.-]+' | sort | tr '\n' ' ')"
    if [ "$keys" = "com.apple.security.device.audio-input " ]; then
        pass "권한 항목(entitlements)이 마이크 하나뿐임"
    else
        fail "권한 항목(entitlements)이 마이크 하나뿐임" "$keys"
    fi

    local syntax_ok=1
    for script in scripts/*.sh; do
        bash -n "$script" 2>/dev/null || { syntax_ok=0; fail "셸 스크립트 문법: $script"; }
    done
    [ "$syntax_ok" -eq 1 ] && pass "셸 스크립트 문법 오류 없음"
    expect_empty "셸 스크립트가 암호를 명령줄 인자로 넘기지 않음" "$(grep -nE '(-p|-k|-P|--password) +"?\$\{?[A-Z_]*PASSWORD' scripts/*.sh | grep -v 'security-check.sh')"
    expect_empty "셸 스크립트에 따옴표 없는 rm -rf 변수 없음" "$(grep -nE 'rm -rf +\$[A-Za-z_{]' scripts/*.sh | grep -v 'security-check.sh')"

    if command -v shellcheck >/dev/null 2>&1; then
        expect_empty "shellcheck 통과" "$(shellcheck -S warning scripts/*.sh 2>&1)"
    else
        skip "shellcheck 미설치 (brew install shellcheck)"
    fi
    if command -v gitleaks >/dev/null 2>&1; then
        if gitleaks detect --no-banner --redact -l error >/dev/null 2>&1; then pass "gitleaks 통과"; else fail "gitleaks 통과" "$(gitleaks detect --no-banner --redact 2>&1 | tail -6)"; fi
    else
        skip "gitleaks 미설치 (brew install gitleaks)"
    fi
}

artifact_checks() {
    local zip="$1" work app binary entitlements info
    [ -f "$zip" ] || { fail "배포 파일이 있음: $zip"; return; }
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' RETURN

    expect_empty "zip에 숨김 부가 파일(._*, __MACOSX, .DS_Store) 없음" "$(unzip -Z1 "$zip" | grep -E '(^|/)\._|__MACOSX|\.DS_Store')"
    expect_empty "zip에 앱 묶음 밖의 파일 없음" "$(unzip -Z1 "$zip" | grep -vE '^FreeTypeLess\.app/')"

    unzip -q "$zip" -d "$work" 2>/dev/null
    app="$work/FreeTypeLess.app"
    binary="$app/Contents/MacOS/FreeTypeLess"
    [ -x "$binary" ] || { fail "zip을 일반 unzip으로 풀면 실행 파일이 있음"; return; }

    if codesign --verify --deep --strict "$app" 2>/dev/null; then pass "일반 unzip으로 푼 뒤에도 서명이 유효함"; else fail "일반 unzip으로 푼 뒤에도 서명이 유효함" "$(codesign --verify --deep --strict "$app" 2>&1)"; fi

    info="$(codesign -dvvv "$app" 2>&1)"
    printf '%s' "$info" | grep -q '^Authority=Developer ID Application:' && pass "Developer ID 인증서로 서명됨" || fail "Developer ID 인증서로 서명됨"
    printf '%s' "$info" | grep -q '^Authority=Apple Root CA' && pass "인증서 체인이 Apple Root CA까지 이어짐" || fail "인증서 체인이 Apple Root CA까지 이어짐"
    printf '%s' "$info" | grep -qE 'flags=0x[0-9a-f]+\(.*runtime.*\)' && pass "강화 런타임이 켜져 있음" || fail "강화 런타임이 켜져 있음"
    printf '%s' "$info" | grep -q '^Timestamp=' && pass "보안 타임스탬프가 있음" || fail "보안 타임스탬프가 있음"
    if printf '%s' "$info" | grep -q 'Signature=adhoc'; then fail "임시(ad-hoc) 서명이 아님"; else pass "임시(ad-hoc) 서명이 아님"; fi

    entitlements="$(codesign -d --entitlements - --xml "$app" 2>/dev/null | grep -oE 'com\.apple\.[A-Za-z0-9.-]+' | sort -u | tr '\n' ' ')"
    if [ "$entitlements" = "com.apple.security.device.audio-input " ]; then
        pass "서명된 권한 항목이 마이크 하나뿐임 (get-task-allow, 라이브러리 검증 예외 없음)"
    else
        fail "서명된 권한 항목이 마이크 하나뿐임" "$entitlements"
    fi

    if xcrun stapler validate "$app" >/dev/null 2>&1; then pass "공증 결과가 앱에 붙어 있음"; else fail "공증 결과가 앱에 붙어 있음"; fi
    local assessment
    assessment="$(spctl --assess --type execute --verbose=2 "$app" 2>&1)"
    if printf '%s' "$assessment" | grep -q 'accepted' && printf '%s' "$assessment" | grep -q 'Notarized Developer ID'; then
        pass "Gatekeeper가 '공증된 Developer ID'로 받아들임"
    else
        fail "Gatekeeper가 '공증된 Developer ID'로 받아들임" "$assessment"
    fi

    expect_empty "실행 파일에 홈 폴더 경로 없음" "$(strings -a "$binary" | grep -E '/Users/[A-Za-z0-9._-]+|/home/[A-Za-z0-9._-]+' | head -5)"
    expect_empty "실행 파일에 이메일 주소 없음" "$(strings -a "$binary" | grep -E '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.(com|net|org|io|kr|xyz)' | grep -vE 'apple\.com|noreply' | head -5)"
    expect_empty "실행 파일이 시스템 밖의 동적 라이브러리를 쓰지 않음" "$(otool -L "$binary" | tail -n +2 | awk '{print $1}' | grep -vE '^(/System/Library/|/usr/lib/)')"
    expect_empty "앱 묶음에 인증서·키·자격 증명 파일 없음" "$(cd "$app" && find . -type f | grep -E '\.(cer|p12|pem|key|p8|keychain-db|mobileprovision)$|password|\.env')"
    expect_empty "앱 묶음에 예상 밖의 실행 파일 없음" "$(cd "$app" && find . -type f -perm +111 | grep -v '^./Contents/MacOS/FreeTypeLess$')"

    local plist="$app/Contents/Info.plist"
    [ "$(/usr/libexec/PlistBuddy -c 'Print :LSUIElement' "$plist" 2>/dev/null)" = "true" ] && pass "메뉴 막대 전용 앱으로 표시됨" || fail "메뉴 막대 전용 앱으로 표시됨"
    [ -n "$(/usr/libexec/PlistBuddy -c 'Print :NSMicrophoneUsageDescription' "$plist" 2>/dev/null)" ] && pass "마이크 사용 목적 문구가 있음" || fail "마이크 사용 목적 문구가 있음"
    expect_empty "Info.plist에 필요 없는 권한 문구·URL 스킴 없음" "$(/usr/libexec/PlistBuddy -c Print "$plist" 2>/dev/null | grep -E 'UsageDescription|CFBundleURLTypes|NSAppleEventsUsage|NSAllowsArbitraryLoads' | grep -v NSMicrophoneUsageDescription)"
    for name in LICENSE.txt NOTICE.txt; do
        [ -f "$app/Contents/Resources/$name" ] && pass "라이선스 고지 포함: $name" || fail "라이선스 고지 포함: $name"
    done
}

echo "== 저장소 검사"
repo_checks
if [ -n "$ARTIFACT" ]; then
    echo "== 배포 파일 검사: $ARTIFACT"
    artifact_checks "$ARTIFACT"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
    echo "결과: ${CHECKS}개 검사 모두 통과"
else
    echo "결과: ${CHECKS}개 중 ${FAILURES}개 실패"
    exit 1
fi
