#!/bin/bash
# Mac이나 윈도우(Git Bash)에서 dist/Bori.exe 와 전달용 dist/Bori-windows.zip 을 만든다. Go 1.24 이상.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p dist
go run ./windows/syso windows/rsrc_windows_amd64.syso
GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H=windowsgui" -o dist/Bori.exe ./windows
if command -v ditto >/dev/null; then
  rm -f dist/Bori-windows.zip
  zip -q -X -j dist/Bori-windows.zip dist/Bori.exe Resources/Fonts/Gaegu-OFL.txt # 글꼴 라이선스를 함께 전달
fi
ls -lh dist/Bori.exe
