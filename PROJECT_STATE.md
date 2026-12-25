# 프로젝트 현황 (12월 17일 기준)

Godot 4 생활·스토리 시뮬레이션. 28일, 하루 2슬롯. 게임 시작일 2026-11-16 (`calendar.json`).
Godot 실행 검증은 한 번도 하지 않았다. 아래 "검증됨"은 모두 정적 점검(JSON 파싱, GDScript 구문 파서, 참조 검사)이다.

---

## 0. 개발 정책 (사용자 결정)

- **MVP 단계에서는 배경 그림(월페이퍼)을 넣지 않는다.** 장소와 장면의 배경은 절차적 배경(`visuals.json`)으로 간다.
- **MVP 이후 업그레이드 단계에서 배경을 에셋으로 삽입한다.** 코드 수정 없이 들어가도록 이미 열어 두었다.
  - 장소 씬: Inspector의 `background`에 그림을 지정하거나, 프로필의 `texture`에 경로를 적는다.
  - 대사 화면 모드: 대사 파일 header의 `background` 또는 호출 파라미터 `background`.
  - 우선순위: 지정 그림 > 프로필 `texture` > 절차적 배경. 시간·계절 색조(`layers`)는 그림 위에도 곱해진다.
- 따라서 MVP에서는 배경 에셋 없이 완성도를 판단하고, 배경 관련 작업(도안, 해상도, 파일 규격)은 업그레이드 단계로 미룬다.

---

## 1. 한눈에 보기

| 항목 | 상태 |
|---|---|
| JSON 파일 | 227개 전부 파싱 통과 (pack 177개) |
| GDScript 구문 | 24개 파일 `gdparse` 통과 |
| 조건·효과 type | 데이터에서 쓰는 조건 18종, 효과 5종이 `gamestate.gd`에 모두 구현됨 |
| 계절 점검 | 계절 조건 때문에 후보가 전부 사라지는 달 0곳 |
| 대사 린트 | 대사 172개·544줄, 오류 0, 경고 3(긴 줄: `street_arrive_map`, `street_board_1`, `talk_mio_3`) (12/24) |
| 도달 가능성 | 조건 454개·효과 422개·장면 목록 45개 분석, 의심 0건 (12/19) |
| 시각 규칙 점검 | 문제 0건 |
| 대사 파일 | pack 170개 (변형 파일 포함) |
| 장면 표 | 13개 장소 묶음, 70개 항목 |
| 행동 | 23개, 그중 8개에 `flavor` 대사 |
| 누락 | 사용자 소유 대사 6개 (4절) |
| 실제 동작 | 미검증 |

---

## 2. 폴더와 파일

```
story_pack/                      (zip 210개 항목)
├─ resources/
│  ├─ actions/actions.json       행동 표 (flavor 포함)
│  ├─ dialogues/                 대사 JSON 170개 (+ .cold 등 변형)
│  ├─ events/week_events.json
│  ├─ locations/scenes.json      장소별 장면 표
│  ├─ missions/  tutorials/
│  └─ visuals/visuals.json       시각 규칙 프로필·간판 글자표·레이어
├─ scenes/locations/             investigation, riverside, temple
├─ scripts/
│  ├─ gamestate.gd  hub.gd  dialogue_runner.gd  save_manager.gd  screen_manager.gd
│  ├─ locations/location_scene.gd
│  └─ visual/ visual_look.gd  procedural_backdrop.gd  procedural_marker.gd
├─ tools/                        season_lint.py, visuals_check.py, project_audit.py
└─ SEASON_GUIDE.md  VISUAL_GUIDE.md  CHANGED_FILES.md
```

**zip 밖 파일 (프로젝트의 같은 이름 파일을 덮어쓴다. class_name 중복을 피하려고 zip에서 뺐다)**

| 파일 | 내용 |
|---|---|
| `game_calendar.gd` | 계절·기후, `variant_keys`. 없으면 NEW GAME에서 Parser Error |
| `calendar.json` | `seasons`, `month_tags` 추가 (선택) |
| `dialogue_overlay.gd` | 화면 모드 `look`, 오버레이가 위에 있으면 입력 무시, `text`를 `str()`로, 재생 기록 |
| `save_manager.gd` | 12/19 개편: 슬롯·자동 저장·백업·버전 이관 (autoload. pack의 `scripts/save_manager.gd`) |
| `hub.gd` | 하루가 끝나면 `SaveManager.autosave()` 호출 (pack의 `scripts/hub.gd`) |
| `screen_manager.gd` | 디버그 빌드에서 F1 패널 생성 (autoload. pack의 `scripts/screen_manager.gd`) |
| `dialogue_box.gd` | 내레이션 때 본문이 숨겨지지 않게 보호, `chars_per_second` 0 보호 |
| `speakers.gd` | 조건부 `alias`, 초상 지연 로드·캐시 |

pack의 `scripts/`와 루트 사본은 동일하다 (gamestate, hub, dialogue_runner, save_manager, screen_manager, location_scene, actions.json 비교 완료).

---

## 3. 구조와 알고리즘

### 대사가 화면에 나오기까지
1. 장소 씬이 열린다 → 화면 id가 시각 프로필 id (`VisualLook.resolve`). 배경은 지정 그림 > 프로필 텍스처 > 절차적 배경 순.
2. 대상을 누른다 (장소의 상호작용 id 또는 허브의 행동 id).
3. `GameState.pick_scene`이 장면표에서 고른다. 위에서부터 조건이 맞는 첫 항목이 이긴다. 없으면 `random` 풀에서 뽑는다.
   - 조건: 시간·요일·`season`·`month`·`climate`·플래그·횟수·친밀도·단서 등. `not` 수정자 지원.
   - `once`는 한 번만, `cooldown_days`는 마지막 재생일로부터 N일간 제외 (`scene_last_<id>` 플래그).
   - 맞는 장면이 없으면 기본 대사, 행동이면 `flavor`.
4. `DialogueRunner.load_file`이 `이름.<계절>.json` → `이름.<기후>.json` → `이름.json` 순으로 읽는다.
5. 줄의 `if`를 파일을 여는 시점에 판정해, 안 맞는 줄은 뺀다.
6. `DialogueOverlay`가 한 줄씩 `Speakers.get_speaker`로 화자를 만들고 `DialogueBox`가 타자 효과로 보여 준다. `advance` 입력은 "타이핑 중이면 즉시 완성, 아니면 다음 줄".
7. 끝나면 `finished` → 허브가 효과(자원·xp·단서·플래그)를 적용하고 상태줄에 변화를 표시한다.

### 계절·기후
- `GameCalendar.variant_keys(day)`가 계절을 먼저, 그다음 달 태그(`cold`, `hot`, `rainy` 등)를 돌려준다.
- 기본값은 코드에 있고 `calendar.json`의 `seasons`·`month_tags`가 덮어쓴다. 겨울 대사를 여름에 쓰지 않게 하는 두 장치는 장면 조건(`season`/`climate`)과 대사 변형 파일이다.
- 새 계절 대사를 추가한 뒤에는 `tools/season_lint.py`로 후보가 비는 달이 없는지 확인한다.

### 반복 방문 보상
시간을 쓰는 방문은 보상이 있어야 한다는 원칙. 강변·절 장면에 `cooldown_days: 1`이 붙은 소규모 보상 풀을 두었다 (마음 +1, 일본어 xp 등). 행동에는 `REPEAT_FADE`가 있다.

### 시각 규칙 (외부 그래픽 없이)
`visuals.json`의 프로필(색, 바닥, 모티프 arcade/grid/water, 간판 글자표)과 공용 레이어(저녁 #2b2347, 추위, 비, 여름)를 시간·계절 조건으로 겹친다. 그림 파일을 지정하면 그림이 우선한다.

---

### 디버그 도구 (12/17, 디버그 빌드 전용)
- **F1 패널**(`scripts/debug/debug_panel.gd`): 날짜 이동·슬롯 채우기·하루 끝내기·자원 증감, 플래그·단서·호감도 편집, 대사 id 즉시 재생, **장면표 판정**(장소 id나 행동 id를 넣으면 항목별로 선택됨/가려짐/조건 불일치/once 소진/쿨다운을 표시).
- **재생 기록**(`debug_coverage.gd`): 대사가 열릴 때마다 `user://debug_coverage.json`에 누적. 패널의 [미재생 대사 목록]으로 한 번도 안 나온 대사를 본다. 새 게임을 시작해도 지워지지 않는다.
- 날짜 이동은 정산 없이 값만 바꾼다. 패널 재생(`debug: true`)은 기록에서 제외된다.
- export한 게임에는 패널이 만들어지지 않는다 (`OS.is_debug_build()`).

---

## 4. 열린 문제

### 사용자 입력이 필요한 것
| # | 항목 | 비고 |
|---|---|---|
| 1 | 사용자 소유 대사 6개 없음: `action_greet_residents`, `action_shopping`, `event_story_entry_settled`, `event_story_entry_unsettled`, `event_w2_late`, `event_w2_reminder` | 파일을 주면 지인 조건을 확인한다 |
| 2 | `speakers.json`과 대사 씬(.tscn)을 못 봤다 | 숫자 화자 id 0(79줄), 4(17줄)가 표에 있는지, `mouse_filter` 설정, `speaker_box` 구조 미확인 |

### 결정 완료 (12/19): 시간을 쓰는 행동의 보상 규칙
- 규칙: 시간을 쓰는 행동은 `rest`(체력 +3, 마음 +2)로는 얻을 수 없는 것(마음, xp, 장면)을 줘야 한다. 체력은 쉬기의 몫.
- 강변·절 외출: 체력 비용 0 (마음 +2, 관찰 xp 1 + 반복 장면 보상).
- `day_trip`: 마음 +6으로 상향, 체력 −2·−4000은 유지, 전용 장면 4개(`day_trip_cold`/`warm`/`sign`/`shop`)가 추가 보상 (마음 +1, 관찰·일본어·친화 xp 1). 낡은 `flavor_day_trip_a/b`는 삭제.
- 상점가 반복 대화 20개에 `cooldown_days: 1` + 작은 보상(마음 +1 또는 친화·관찰·일본어 xp 1). 같은 날 같은 대화는 다시 보상하지 않는다.

### 해야 할 일
- 실제 프로젝트 폴더에서 `python3 tools/project_audit.py <루트>` 실행 (위 6개 누락이 사라지는지).
- Godot 수동 플레이 확인: NEW GAME, 상점가 순서, 행동 버튼의 flavor 대사, 반복 방문 쿨다운, 겨울 대사 노출, 시각 규칙 외관.
- 미지인 주민 내레이션은 임시 문구다.
- Export 전: `*.json`을 non-resource 필터에 포함, 한글·일본어 글꼴 번들.
- **저장 (12/19 개편)**: 자동 저장(슬롯 0, 하루가 넘어갈 때 허브가 호출) + 수동 3슬롯, 덮어쓰기 직전 `.bak` 보관(본 파일 손상 시 대신 읽음), 버전 이관표(`_migrations`), 옛 `debug_save.json`은 1번 슬롯으로 가져옴. `save_game()`=1번 슬롯, `load_game()`=가장 최근 저장, `has_save()`=하나라도 있으면 true라 기존 UI는 그대로 동작한다. **슬롯 선택 화면은 아직 없다**(씬 작업 필요). 일시정지 메뉴의 저장·불러오기 버튼은 아직 디버그 빌드에서만 보인다 (`game_pause.gd`의 `for button ... visible = OS.is_debug_build()`를 `skip_button.visible = OS.is_debug_build()` 한 줄로 바꾸면 릴리스에도 보인다). `SAVE_VERSION`을 올릴 때는 `_migrations`에 변환을 등록해야 이전 저장이 열린다.

---

## 5. 사용자 소유 파일 (이 버전이 기준)

- `street_veg_chat_a.json`, `street_veg_chat_b.json`, `street_board_1.json`, `street_veg_gift.json`
- 위 6개 누락 파일, `speakers.json`, 모든 `.tscn`, `interactables.gd` 등 제가 수정하지 않은 프로젝트 원본

제 산출물과 겹치면 사용자 버전을 우선한다.

---

## 6. 적용 순서

1. `game_calendar.gd`를 프로젝트에 덮어쓴다 (`calendar.json`은 선택).
2. `story_pack.zip`을 풀어 `res://`에 합친다.
3. `dialogue_overlay.gd`, `dialogue_box.gd`, `speakers.gd`를 덮어쓴다.
4. 에디터를 다시 열고 NEW GAME으로 시작해 오류 출력을 확인한다.
5. 오류가 있으면 메시지 전체를 보내 준다.

---

## 7. 점검 도구

| 도구 | 용도 |
|---|---|
| `tools/project_audit.py <루트>` | JSON 파싱, 대사 줄 형식, 기본본 없는 변형, 표가 가리키는 대사 누락, 조건·효과 type |
| `tools/dialogue_lint.py <루트>` | 대사 품질: 숫자 화자 id가 `speakers.json`에 있는지, 이름을 알기 전에 이름을 부르는 줄, 호칭 혼용, 한 줄 길이(경고 75자·오류 120자), 따옴표·괄호 짝, 말줄임표 혼용. 규칙은 `tools/dialogue_lint_rules.json` (새 인물은 `names`에 추가). 결과 오류 0 / 경고 3 (12/24) |
| `tools/reachability.py <루트>` | 조건은 있는데 채울 방법이 없는 곳(켜는 곳 없는 플래그·단서, 불가능한 횟수·능력치, 게임 기간 밖 조건, 조건 안의 모순, 앞 항목이 뒤를 가리는 장면표) |
| `tools/season_lint.py [resources 폴더]` | 계절 조건으로 후보가 모두 사라지는 달 탐지 |
| `tools/visuals_check.py` | 시각 규칙 프로필 일관성 |
| `gdparse <파일>` (`pip install "gdtoolkit==4.*"`) | GDScript 구문 |

---

## 8. 관련 문서

- `CHANGED_FILES.md` — 12월 6일 이후 변경 파일 목록
- `story_pack/SEASON_GUIDE.md`, `VISUAL_GUIDE.md` — 계절·시각 규칙 작성법
- `street_seed_ledger.md` — 상점가 떡밥 15개와 회수 대응표 (마쓰다)
- 온라인 문서: 중간 검토 보고서, 개발 진행 보고서 (12월 11일 기준)
