# 몽글

항상 위에 떠 있는 고양이 "보리" 시계. macOS와 윈도우에서 쓸 수 있다.

- 클릭: 달력 / 드래그: 이동 / 우클릭: 타이머, 캐릭터, 설정, 종료
- 퇴근까지 남은 시간을 보여 주고, 퇴근시간이 되면 알려 준다
- **보리 (자동):** 앉은 지 10분이 지나거나 퇴근시간이 지나면 엎드리고, 30분이 지나면 몸을 말고 잔다. 클릭하면 깨어난다
- **산책:** 앉아 있는 동안 가끔 옆으로 걸어갔다가 제자리로 돌아온다. 우클릭 메뉴에서 끌 수 있다

## 설치

**내려받기:** [윈도우](https://github.com/valorjj/switf-app/releases/latest/download/Mongle-windows.zip) · [macOS](https://github.com/valorjj/switf-app/releases/latest/download/Mongle-mac.zip)

### 윈도우 10, 11
1. `Mongle-windows.zip`의 압축을 풀고 `Mongle.exe`를 원하는 폴더에 둔 뒤 실행한다. 설치 과정은 없다.
2. "Windows의 PC 보호" 창이 나오면 **추가 정보 → 실행**을 누른다. 서명하지 않은 앱이라 나오는 안내다.
3. 우클릭 → **퇴근시간**에서 시간을 맞춘다. 작업 표시줄 오른쪽의 아이콘으로도 메뉴를 열 수 있다.

지울 때는 종료한 뒤 `Mongle.exe`와 `%AppData%\Mongle` 폴더를 지운다.

### macOS 14 이상
1. `Mongle-mac.zip`의 압축을 풀고 앱을 **응용 프로그램** 폴더로 옮긴다.
2. 앱을 한 번 연다. 확인할 수 없다는 경고가 나오면 닫는다.
3. **시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기**를 누른다. 처음 한 번만 하면 된다.

## 빌드
- macOS: `./scripts/build.sh` → `dist/Mongle.app`, `dist/Mongle.zip` (Xcode 불필요)
- 윈도우: `./scripts/build-windows.sh` → `dist/Mongle.exe` (Go 1.24 이상, Mac에서도 빌드됨)

`v0.2.0`처럼 v로 시작하는 태그를 push하면 GitHub가 빌드하고 점검해 릴리스를 올린다.

캐릭터 만들기는 [docs/rigging.md](docs/rigging.md)를 본다. 직접 만든 캐릭터 불러오기는 macOS에서만 된다.

## 라이선스와 출처
- 코드: [MIT](LICENSE)
- 보리 이미지: MIT에서 제외한다. [LICENSE-images.md](LICENSE-images.md)를 따른다
- 보리: 직접 키우는 고양이의 사진으로 만들었다
- 글꼴: [Gaegu](Resources/Fonts/Gaegu-OFL.txt) (SIL Open Font License 1.1)
