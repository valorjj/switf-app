# 파츠 리깅 가이드

캐릭터를 부위별 PNG로 나누고, 부위마다 회전 중심과 움직임을 적는 방식이다.
`Resources/Characters/moka`(기본)와 `bori-lying`(머리·꼬리 관절 포함)이 완성된 예시다.

## 1. 파츠 나누기
Procreate, Photoshop, Figma처럼 레이어가 있는 도구를 쓴다.

- 레이어: 꼬리, 왼쪽 귀, 오른쪽 귀, 몸, 머리, 눈(뜬/감은/웃는), 입(보통/웃는)
- 귀와 꼬리의 뿌리는 머리와 몸 뒤로 넉넉히 이어 그린다. 그래야 움직일 때 틈이 안 보인다.
- 귀를 떼어낸 자리의 머리 윤곽선도 이어 그린다.
- **모든 레이어를 같은 캔버스 크기(예: 600×600)의 투명 PNG로** 내보낸다. 위치를 따로 맞출 필요가 없다.

## 2. rig.json 쓰기
목록의 위쪽이 뒤, 아래쪽이 앞이다.

    {
      "name": "내 캐릭터",
      "parts": [
        { "image": "tail.png", "anchor": [0.62, 0.84], "motion": { "degrees": 7, "period": 2.2 } },
        { "image": "ear-left.png", "anchor": [0.36, 0.36], "motion": { "degrees": 11, "period": 0.7, "rest": 3.4 } },
        { "image": "body.png" },
        { "image": "eyes-open.png", "show": ["normal"] },
        { "image": "eyes-closed.png", "show": ["blink"] },
        { "image": "eyes-happy.png", "show": ["happy"] }
      ]
    }

| 값 | 뜻 |
|---|---|
| `anchor` | 회전 중심. 왼쪽 위 `[0,0]`, 오른쪽 아래 `[1,1]`. 귀와 꼬리는 뿌리 위치 |
| `degrees` | 흔들리는 각도. 2~4는 미세하게, 10 이상은 크게 |
| `period` | 한 번 움직이는 시간(초) |
| `rest` | 쉬는 시간(초). 넣으면 가끔 쫑긋, 빼면 계속 살랑살랑 |
| `phase` | 시작 시점(초). 양쪽 귀를 엇갈리게 할 때 |
| `joint` | 함께 움직일 관절 이름. `joints`에 `"head": { "anchor": …, "motion": … }`를 정의하고, 머리·귀·눈·입에 `"joint": "head"`를 넣으면 머리 전체가 갸웃한다 |
| `scale`, `top` | (캐릭터 전체) 크기 배율과 캔버스 위쪽의 빈 비율. 옆으로 긴 자세에 쓴다 |
| `bubble` | (캐릭터 전체) 말풍선을 붙일 쪽: `left`, `right`. 빼면 가운데 |
| `show` | 보이는 표정: `normal`, `blink`, `happy`. 빼면 항상 보임 |

`happy`는 클릭, 드래그, 타이머 종료, 퇴근 때 나온다.

## 3. 불러오기
우클릭 → 설정 → **이미지 또는 파츠 폴더 불러오기**에서 폴더를 고른다.
고친 뒤에는 다시 불러와야 반영된다.
