#!/bin/bash
# dist/Mongle.app 과 전달용 dist/Mongle.zip 을 만든다.
set -euo pipefail
cd "$(dirname "$0")/.."
APP=dist/Mongle.app
# 두 아키텍처를 서로 다른 폴더에서 동시에 빌드한다.
swift build -c release --product Mongle --triple arm64-apple-macosx14.0 --scratch-path .build/arm & A=$!
swift build -c release --product Mongle --triple x86_64-apple-macosx14.0 --scratch-path .build/intel & B=$!
wait $A; wait $B
rm -rf "$APP" dist/Mongle.zip
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create -output "$APP/Contents/MacOS/Mongle" \
  "$(swift build -c release --triple arm64-apple-macosx14.0 --scratch-path .build/arm --show-bin-path)/Mongle" \
  "$(swift build -c release --triple x86_64-apple-macosx14.0 --scratch-path .build/intel --show-bin-path)/Mongle"
cp -R Resources/Characters Resources/Fonts "$APP/Contents/Resources/"
ICONS=.build/AppIcon.iconset; mkdir -p "$ICONS"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/icon.png --out "$ICONS/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/icon.png --out "$ICONS/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Mongle</string>
<key>CFBundleIdentifier</key><string>local.mongle.app</string>
<key>CFBundleName</key><string>Mongle</string>
<key>CFBundleDisplayName</key><string>몽글</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" dist/Mongle.zip
codesign --verify --strict "$APP" && lipo -archs "$APP/Contents/MacOS/Mongle" && ls -lh dist/Mongle.zip
