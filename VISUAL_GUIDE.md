# 시각 규칙 (그림 파일 없이)

시각 규칙은 **장소 씬이 열릴 때**와 **화면 모드 대사가 재생될 때**만 적용된다. 허브, 상태줄, 일반 오버레이 대사에는 영향이 없다.
데이터는 `resources/visuals/visuals.json` 하나다. 이 파일이 없으면 기존 화면이 그대로 나온다.

## 구조
- `profiles`: 프로필 id -> 규칙. 장소 씬은 화면 id(`investigation` 등)를 id로 쓴다.
  - `palette`: top, bottom(하늘 그라데이션), ground(바닥), accent(표시 색), ink(간판 글자색)
  - `sign`: 큰 간판 글자(`text`)와 한글 설명(`sub`). `sign_alpha`(기본 0.18), `sign_tone`("light"면 흰색)
  - `motif`: arcade, grid, water, none. `ground_y`: 바닥 높이 비율
  - `marker`: 상호작용 대상에 표시를 붙인다. 있으면 대상의 임시 Sprite2D를 숨긴다
  - `show_signs` + `signs`: 상호작용 id -> 대상 위 간판 글자
  - `texture`: 배경 그림 경로 (선택)
- `layers`: 모든 프로필에 공통으로 얹는 색조. `{"if":[조건], "tint":"#색", "strength":0~1, "set":{값 덮어쓰기}}`. 조건은 time, season, month, climate 등 `GameState.check`와 같다. 프로필 안에도 `layers`를 둘 수 있다.

## 그림을 나중에 쓸 때
배경 우선순위: LocationScene의 `background`(Inspector) > 프로필의 `texture` > 절차적 배경. 그림을 지정해도 색조(`layers`)는 그림에 곱해진다. 코드 수정은 필요 없다.

## 화면 모드 대사
대사 파일 header에 `"look": "scene_dark"`처럼 쓰거나 `push`/`show_screen` 파라미터에 `look`을 넘긴다. `background` 그림이 없을 때만 쓰인다.

## 점검
`python3 tools/visuals_check.py .` : 색 문자열, signs의 상호작용 id가 씬에 있는지 확인한다.
