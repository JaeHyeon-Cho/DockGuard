#!/bin/bash
# Sparkle 업데이트용 zip과 appcast.xml을 dist/에 만든다 (docs/VERSIONING.md 5장 7단계).
#   scripts/make-appcast.sh <앱 경로> <릴리스 설명 HTML 파일>
# - 버전·빌드 번호는 앱의 Info.plist에서 읽는다.
# - 서명은 이 Mac 로그인 키체인의 Sparkle 개인 키로 한다 (sign_update). 키가 없으면 멈춘다.
# - 결과: dist/DockGuard-X.Y-update.zip, dist/appcast.xml → 둘 다 GitHub Release에 첨부한다.
set -euo pipefail

APP=${1:?앱 경로}; NOTES=${2:?릴리스 설명 HTML 파일}
cd "$(dirname "$0")/.."
REPO=JaeHyeon-Cho/DockGuard
BIN=build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin
[ -x "$BIN/sign_update" ] || { echo "Sparkle 도구가 없어요. 먼저 xcodebuild로 빌드하세요 ($BIN)"; exit 1; }

VERSION=$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")
BUILD=$(plutil -extract CFBundleVersion raw "$APP/Contents/Info.plist")
MINOS=$(plutil -extract LSMinimumSystemVersion raw "$APP/Contents/Info.plist")
ZIP=dist/DockGuard-$VERSION-update.zip

mkdir -p dist
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
SIG=$("$BIN/sign_update" "$ZIP")     # sparkle:edSignature="…" length="…"

cat > dist/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>DockGuard</title>
    <link>https://github.com/$REPO</link>
    <item>
      <title>DockGuard $VERSION</title>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$MINOS</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://github.com/$REPO/releases/tag/v$VERSION</sparkle:fullReleaseNotesLink>
      <description><![CDATA[
$(cat "$NOTES")
      ]]></description>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <enclosure url="https://github.com/$REPO/releases/download/v$VERSION/DockGuard-$VERSION-update.zip" $SIG type="application/octet-stream"/>
    </item>
  </channel>
</rss>
XML
xmllint --noout dist/appcast.xml
echo "만듦: $ZIP, dist/appcast.xml ($VERSION, 빌드 $BUILD)"
