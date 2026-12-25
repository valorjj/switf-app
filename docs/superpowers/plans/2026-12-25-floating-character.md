# 몽글 Implementation Plan

**Goal:** 귀·꼬리·표정이 따로 움직이는 플로팅 캐릭터 앱
**Architecture:** MongleCore(순수 로직) ← Mongle(AppKit 패널 + SwiftUI), AssetGen(기본 캐릭터 PNG 생성)
**Spec:** ../specs/2026-12-25-floating-character-design.md

## Review Focus
- 퇴근시간이 없는 요일 → 문구 없음
- 잠자기 후 깨어남 → 타이머는 종료 시각 기준으로 계산
- 파츠 이미지 누락, 폴더 밖 경로 → 불러오기 거부
- 화면 밖으로 드래그, 모니터 분리 → 화면 안으로 복귀
- 배경이 있는 이미지 → 배경 제거 시도, 실패하면 원본 사용

## Tasks
- [x] 1. `WorkSchedule.status(at:calendar:)`, `Countdown`, `MonthGrid` + 테스트
- [x] 2. `Rig.load(from:)`, `Motion.angle(at:)`, `Rig.expression(at:happy:)` + 테스트
- [x] 3. AssetGen: 모카 파츠 PNG, rig.json, 아이콘
- [x] 4. FloatingPanel, CharacterView, BubbleView, 메뉴, 설정
- [x] 5. scripts/build.sh: 유니버설 .app, ad-hoc 서명, zip
- [x] 6. 실행 확인
