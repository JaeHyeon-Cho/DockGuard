#!/bin/sh
# 1024 원본으로 AppIcon.appiconset의 크기별 PNG를 만든다.
# 사용: sh Config/icon/make-iconset.sh  (프로젝트 루트에서)
set -e
SET=DockGuard/Assets.xcassets/AppIcon.appiconset
SRC=$SET/icon_512x512@2x.png
swift Config/icon/make-icon.swift "$SRC"
for s in 16 32 128 256 512; do
  sips -z $s $s "$SRC" --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  [ $s -ne 512 ] && sips -z $d $d "$SRC" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
echo "만듦: $SET"
