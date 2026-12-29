# numbering1 (미즈키 하우스)

Godot 4.7 (Mobile 렌더러)로 만드는 생활·스토리 시뮬레이션. 도쿄 스가모의 쉐어 하우스 "미즈키 하우스"에 입주한 외국인 주인공이 28일 동안 정착하며, 2호실의 전 입주자 "하루카"의 행방을 추적한다.

- 기간: 4주(28일), 하루 2칸(낮·저녁). 시작일 2026-11-16 (`calendar.json`)
- 데이터 중심: 행동·이벤트·장면·대사가 모두 JSON. 코드는 규칙만 가진다
- 최종 갱신: 2026-12-29. **Godot 실행 검증은 아직 한 번도 하지 않았다.** 아래 "검증됨"은 정적 점검(JSON 파싱, GDScript 구문, 참조·도달 가능성, 린트)이다

## 현재 상태

| 항목 | 상태 |
| --- | --- |
| MVP 범위 | 게임 루프(행동·정산·주간 목표), 입주민 4명, 상점가·강가·신사, 단서 6개, 엔딩 연쇄, 저장·불러오기, 디버그 도구 |
| 대사 | 177개 파일, 555줄 (사용자 소유 6개 별도) |
| 이벤트 | 17개 (`week_start` `day_start` `night` `week_end`) |
| 행동 | 23개 |
| 정적 점검 | JSON 파싱 오류 0, `gdparse` 통과, `project_audit` 0건, `reachability` 의심 0건, `dialogue_lint` 오류 0 / 경고 3 |
| 미검증 | 모든 실행 동작: NEW GAME, 저장·불러오기, F1 패널, 장면 순서, 화면 표시 |
| 배경 그림 | MVP에서는 넣지 않는다. 절차적 배경(`visuals.json`) 사용, 그림은 MVP 이후 에셋으로 삽입 (코드 수정 없이 들어가도록 슬롯이 열려 있다) |

## 최근 변경 (12/28)

흐름 검토 결과 7건을 고쳤다 (자세한 내용은 `FLOW_REVIEW.md`).

1. **시간대 판정:** 행동이 대사보다 먼저 칸을 써서 낮 외출 장면이 저녁으로 판정되던 문제. `GameState.activity_time`으로 행동이 시작된 시간대를 유지한다
2. **엔딩 순서:** 유대(아침) → 귀환(저녁) → 노인 후속 → 생활 → 마무리
3. **`night` trigger 신설:** 밤 장면은 `day_start`가 아니라 `night`(마지막 칸 이후, 정산 전)에서 재생한다
4. **이벤트 `priority`:** 같은 trigger에서 큰 값이 먼저, 같으면 파일 순서
5. 저녁 전용 `talk_mio`의 아침 대사 수정, `e_first_shift` 재생 기간 제한, `e_festival_alone` 추가
6. 재생 순서 추적기 `FlowTrace` (`user://flow_trace.json`, 디버그 빌드 전용)
7. 시간 단어 점검 도구 `tools/time_lint.py`

## 핵심 규칙

**하루의 흐름:** `week_start` → `day_start` → 행동 2번(낮·저녁) → `week_end`(주 마지막 날) → `night` → 정산(식사·청구·수면) → 날짜 장면 → 자동 저장 → 다음 날.
같은 trigger에서는 조건에 맞는 이벤트 **하나만** 재생한다.

**장면 선택:** `pick_scene`은 위에서부터 조건이 맞는 첫 일반 장면을 고르고, 없으면 `random` 장면 중 하나를 고른다. `once`, `cooldown_days`, `if`(시간·요일·계절·기후·플래그·횟수·호감·단서)를 지원한다. 계절 변형은 `이름.<계절>.json`, `이름.<기후>.json` 순으로 찾는다.

**줄거리 골격**

| 요소 | 내용 |
| --- | --- |
| 1주 | 정착 체크리스트(전입신고·보험·계좌·일·장보기·인사) → `settled` → 우편 사건 → `heard_haruka` |
| 입주민 | 미오·켄·웨이·사토. 호감 0/2/4/6에서 대화 1~4단계, 3단계에서 단서 |
| 단서 6개 | memo, photo, notebook, key, ema(신사), bench(강가) |
| 상점가 | 시계점 노인 마쓰다. 하루카가 맡긴 시계의 사연 (`oldman_*` 플래그) |
| 엔딩 | 유대(호감 7 이상 첫 1명) → 귀환(단서 5 이상 완전, 3 이상 부분, 그 외 없음) → 노인 후속 → 생활(월세 납부 여부) → `mvp_end` |

## 폴더

```
story_pack/
├─ resources/
│  ├─ actions/actions.json        행동 표
│  ├─ dialogues/                  대사 JSON (+ .cold/.hot 변형)
│  ├─ events/week_events.json     이벤트 표 (trigger, priority, chance, variants)
│  ├─ locations/scenes.json       장소별 장면 표
│  ├─ missions/                   주간 목표(goals), 인물 보드(board)
│  └─ visuals/visuals.json        절차적 배경 규칙
├─ scripts/                       gamestate, hub, save_manager, screen_manager, 장소·시각·디버그
├─ tools/                         project_audit, reachability, dialogue_lint, time_lint, season_lint, visuals_check
└─ *.md                           PROJECT_STATE, CHANGED_FILES, FLOW_REVIEW, SEASON_GUIDE, VISUAL_GUIDE
```

zip 밖 파일(프로젝트의 같은 이름 파일을 덮어쓴다): `game_calendar.gd`, `dialogue_overlay.gd`, `dialogue_box.gd`, `speakers.gd`, `main.tscn`, `project.godot`. 마지막 두 개는 사용자 버전이 기준이다.

## 도구 (프로젝트 루트에서 `python3 tools/<이름>.py <경로>`)

| 도구 | 하는 일 |
| --- | --- |
| `project_audit.py` | 참조된 대사 파일 누락, JSON 파싱 |
| `reachability.py` | 조건·효과의 플래그·단서가 실제로 켜지는지 |
| `dialogue_lint.py` | 긴 줄, 이름 선공개, 화자 id (`dialogue_lint_rules.json`) |
| `time_lint.py` | 대사의 시간 단어와 재생 시점 대조 (경고 5건은 과거·미래 언급이라 정상) |
| `season_lint.py`, `visuals_check.py` | 계절 후보 공백, 시각 규칙 |

디버그 빌드 전용: F1 패널(날짜·자원·플래그 편집, 대사 즉시 재생, 장면표 판정), `debug_coverage.json`(재생된 대사 기록), `flow_trace.json`(재생 순서).

## 열린 일

**사용자 쪽**
- zip 병합과 덮어쓸 파일 적용 (`CHANGED_FILES.md`), `flow_trace.gd` 누락 주의
- 수동 플레이 확인: NEW GAME, 낮·저녁 외출 장면, 8일 밤 잔치, 엔딩 순서, 저장·불러오기
- `action_greet_residents`의 "오늘 입주한" 문구 (사용자 소유, 수정 권장)
- 일시정지 메뉴의 저장·불러오기 버튼은 릴리스에서 숨겨져 있다 (`game_pause.gd` 한 줄)

**개발 쪽**
- 플롯 확장(보고서: Claude Docs "플롯 확장 개발 및 검토 보고서"): 새 사건 7개, 입주민 개인 서사, 단서 9개 안, 2장 여부. 사용자 결정 대기
- 설정 화면 연결(글자 속도), 슬롯 선택 화면, 후리가나 포함 여부
- Export 전: `*.json`을 non-resource 필터에 포함, 한글·일본어 글꼴 번들, F1 패널이 릴리스에서 빠지는지 확인

## 사용자 소유 파일 (이 버전이 기준)

`street_veg_chat_a.json`, `street_veg_chat_b.json`, `street_board_1.json`, `street_veg_gift.json`, 누락 대사 6개, `speakers.json`, 모든 `.tscn`, `interactables.gd`
