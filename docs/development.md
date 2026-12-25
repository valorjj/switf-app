# 개발 문서

앱을 쓰기만 할 때는 필요 없다. 내려받기는 [README](../README.md)를 본다.

## 빌드
- macOS: `./scripts/build.sh` → `dist/Mongle.app`, `dist/Mongle.zip` (Xcode 불필요)
- 윈도우: `./scripts/build-windows.sh` → `dist/Mongle.exe` (Go 1.24 이상, Mac에서도 빌드됨)

`v0.2.0`처럼 v로 시작하는 태그를 push하면 GitHub가 빌드하고 점검해 릴리스를 올린다.

캐릭터 만들기는 [rigging.md](rigging.md)를 본다. 직접 만든 캐릭터 불러오기는 macOS에서만 된다.
