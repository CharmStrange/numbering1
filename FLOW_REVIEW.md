# 이벤트·등장 흐름 검토와 수정 (12/28)

정적 분석과 수정만 했다. Godot 실행은 하지 않았다 (테스트되지 않음).

## 원인과 수정

| # | 원인 | 수정 |
| --- | --- | --- |
| 0 | `do_action`이 대사·외출 장면보다 먼저 시간 칸을 써서, 낮 행동의 장면 조건 `time: day`가 항상 거짓이었다. 상점가의 낮 전용 장면(`street_old_1~3`, `street_arrive_day`, `street_arrive_weekend`)이 열리지 않을 수 있었다 | `GameState.activity_time`: 행동이 시작된 시간대를 행동이 끝날 때까지 `get_time_id()`가 돌려준다. 허브가 `end_activity()`로 푼다 |
| 1 | 엔딩 연쇄가 저녁(귀환) -> 아침(유대) 순이고, 귀환과 노인 후속 사이에 정산 장면이 끼었다 | `bond -> clue -> oldman_hook -> life -> mvp_end` |
| 2 | `day_start`(아침)에 밤·저녁 장면이 재생됐다 | 새 trigger `night` (마지막 칸 이후, 정산 전). `e_phone_home` `e_noise` `e_festival` `e_settled` `e_first_shift`를 옮김 |
| 3 | 저녁 전용 `talk_mio`에 아침·퇴근 장면 | `talk_mio_1`, `talk_mio_4` 문장 수정 |
| 4 | 조건이 계속 참인 이벤트가 늦게 재생 / 날짜를 놓치면 사라짐 | `e_first_shift`에 `count_max tag:work <= 3`, `e_festival_alone` 추가 (인사 전이면 8일 밤 짧은 장면) |
| 5 | 8일에 등록 독촉과 잔치가 연달아 재생 | 잔치가 밤으로 이동해 분리됨 |
| 6 | 같은 trigger에서 파일 순서가 우선순위 | 이벤트 `priority` (큰 값 먼저, 같으면 파일 순서) |

하루를 닫는 순서: `week_end`(주 마지막 날 저녁) -> `night` -> 정산 -> 날짜 장면.

## 변경 파일

- scripts/gamestate.gd (activity_time, end_activity, get_time_id)
- scripts/hub.gd (night, priority, 엔딩 순서, activity 해제, FlowTrace 기록)
- scripts/locations/location_scene.gd (FlowTrace 기록만)
- scripts/debug/flow_trace.gd (신규), scripts/debug/debug_coverage.gd (FlowTrace 호출 1줄)
- resources/events/week_events.json (priority, night 이동, e_festival_alone)
- resources/dialogues/event_festival_alone.json (신규), talk_mio_1.json, talk_mio_4.json
- tools/time_lint.py (신규: 대사의 시간 단어와 재생 시점 대조)

## 적용 순서와 확인

1. 위 파일을 덮어쓴다. `flow_trace.gd`가 없으면 hub.gd와 location_scene.gd가 파싱 오류가 난다.
2. 새 게임 -> 낮 칸에 상점가 외출: 도착 장면이 `street_arrive_day`(낮)인지, 저녁 칸 외출이면 `street_arrive_evening`인지 본다.
3. 8일 밤: 인사를 했다면 `event_festival`, 안 했다면 `event_festival_alone`.
4. 엔딩 순서: 유대(아침) -> 귀환(저녁) -> 노인 후속 -> 생활.
5. 이상한 순서가 보이면 `user://flow_trace.json`을 보낸다 (디버그 빌드만 기록).

## 아직 남은 것 (사용자 소유 파일이라 수정하지 않음)

- `action_greet_residents`의 "오늘 입주한 사람입니다": 인사를 며칠 늦게 하면 어긋난다. "이번에 입주한 사람입니다"를 권장.
- `time_lint` 경고 5건은 모두 과거·미래를 가리키는 말이라 정상이다 (`event_fridge` 새벽, `event_rent_reminder` 밤, `event_umbrella` 저녁, `talk_ken_chat_b` 아침, `talk_mio_3` 아침).
