#!/bin/bash
# Mac이나 윈도우(Git Bash)에서 dist/Mongle.exe 와 전달용 dist/Mongle-windows.zip 을 만든다. Go 1.24 이상.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p dist
go run ./windows/syso windows/rsrc_windows_amd64.syso
GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H=windowsgui" -o dist/Mongle.exe ./windows
if command -v ditto >/dev/null; then
  rm -f dist/Mongle-windows.zip
  zip -q -X -j dist/Mongle-windows.zip dist/Mongle.exe Resources/Fonts/Gaegu-OFL.txt # 글꼴 라이선스를 함께 전달
fi
ls -lh dist/Mongle.exe
