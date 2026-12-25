# 몽글

항상 위에 떠 있는 고양이 "보리" 시계. macOS와 윈도우에서 쓸 수 있다.

- 클릭: 달력 / 드래그: 이동 / 우클릭: 타이머, 캐릭터, 설정, 종료
- 퇴근까지 남은 시간을 보여 주고, 퇴근시간이 되면 알려 준다
- **보리 (자동):** 앉은 지 10분이 지나거나 퇴근시간이 지나면 엎드리고, 30분이 지나면 몸을 말고 잔다. 클릭하면 깨어난다
- **산책:** 앉아 있는 동안 가끔 옆으로 걸어갔다가 제자리로 돌아온다. 우클릭 메뉴에서 끌 수 있다

## 내려받기

| | 파일 |
|---|---|
| **윈도우 10, 11** | [**Mongle.exe 내려받기**](https://github.com/valorjj/switf-app/releases/latest/download/Mongle.exe) |
| **macOS 14 이상** | [**Mongle-mac.zip 내려받기**](https://github.com/valorjj/switf-app/releases/latest/download/Mongle-mac.zip) |

### 윈도우
1. 내려받은 `Mongle.exe`를 더블클릭합니다. 설치 과정 없이 바로 보리가 나타납니다.
2. "Windows의 PC 보호" 창이 나오면 **추가 정보 → 실행**을 누릅니다.

내려받을 때 브라우저가 "일반적으로 다운로드되지 않는 파일"이라고 막으면, 파일 옆의 **⋯ → 유지**를 누릅니다.
개인이 만든 앱이라 서명이 없어서 나오는 안내입니다. exe를 받을 수 없는 PC라면 [zip 파일](https://github.com/valorjj/switf-app/releases/latest/download/Mongle-windows.zip)을 받아 압축을 풀어 주세요.

퇴근시간은 보리를 우클릭하고 **퇴근시간**에서 맞춥니다.
지울 때는 우클릭 → **몽글 종료**를 누른 뒤 `Mongle.exe`를 지우면 됩니다. 설정까지 지우려면 `%AppData%\Mongle` 폴더도 지웁니다.

### macOS
1. 내려받은 파일의 압축을 풀고 앱을 **응용 프로그램** 폴더로 옮깁니다.
2. 앱을 엽니다. 확인할 수 없다는 경고가 나오면 닫습니다.
3. **시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기**를 누릅니다. 처음 한 번만 하면 됩니다.

퇴근시간은 보리를 우클릭하고 **설정**에서 맞춥니다.

## 라이선스와 출처
- 코드: [MIT](LICENSE)
- 보리 이미지: MIT에서 제외한다. [LICENSE-images.md](LICENSE-images.md)를 따른다
- 보리: 직접 키우는 고양이의 사진으로 만들었다
- 글꼴: [Gaegu](Resources/Fonts/Gaegu-OFL.txt) (SIL Open Font License 1.1)

---
코드를 고치거나 직접 빌드하려는 분은 [개발 문서](docs/development.md)를 보세요.
