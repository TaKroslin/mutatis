#!/bin/bash
# 打包发布件：DMG + ZIP + SHA256SUMS（文件名带版本号，方便 GitHub Release 上传）
set -euo pipefail
cd "$(dirname "$0")/.."

APP="out/Mutatis.app"
VERSION="1.3.0"
DMG="out/MUTATIS-${VERSION}-macOS.dmg"
ZIP="out/MUTATIS-${VERSION}-macOS.zip"
SUMS="out/SHA256SUMS.txt"
STAGE="out/dmg-stage"

[ -d "$APP" ] || { echo "先跑 scripts/build.sh" >&2; exit 1; }

echo "==> 准备暂存目录"
rm -rf "$STAGE" "$DMG" "$ZIP" "$SUMS"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "==> 生成 DMG"
hdiutil create \
  -volname "MUTATIS" \
  -srcfolder "$STAGE" \
  -ov -format UDZO \
  -quiet \
  "$DMG"

echo "==> 校验 DMG"
hdiutil verify "$DMG" >/dev/null && echo "DMG 校验通过"
rm -rf "$STAGE"

echo "==> 生成 ZIP（.app 包）"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "==> 生成 SHA-256 校验和"
( cd out && shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > "$(basename "$SUMS")" )

echo "==> 产物"
ls -lh "$DMG" "$ZIP" "$SUMS" | awk '{print "  " $9 "  " $5}'
cat "$SUMS"
echo "  安装：open ${DMG}，把 Mutatis 拖进 Applications"
