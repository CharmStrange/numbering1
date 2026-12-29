# 변경 파일 목록 (12월 6일 이후, story_pack 기준)


## 수정된 파일 (20개)


### 데이터 (resources) 4개

- resources/actions/actions.json
- resources/events/week_events.json
- resources/locations/scenes.json
- resources/tutorials/hub_tutorial.json

### 대사 (resources/dialogues) 9개

- resources/dialogues/end_clue_full.json
- resources/dialogues/end_life_overdue.json
- resources/dialogues/event_festival.json
- resources/dialogues/event_garbage_bad.json
- resources/dialogues/event_haruka_mail.json
- resources/dialogues/event_rent_reminder.json
- resources/dialogues/event_sick.json
- resources/dialogues/event_w3_postcard.json
- resources/dialogues/river_intro.json

### 씬 (scenes) 1개

- scenes/locations/investigation.tscn

### 스크립트 (scripts) 6개

- scripts/dialogue_runner.gd
- scripts/gamestate.gd
- scripts/hub.gd
- scripts/locations/location_scene.gd
- scripts/save_manager.gd
- scripts/screen_manager.gd

## 새로 추가된 파일 (88개)


### 문서 2개

- SEASON_GUIDE.md
- VISUAL_GUIDE.md

### 대사 (resources/dialogues) 78개

- resources/dialogues/end_oldman_hook.json
- resources/dialogues/flavor_buy_groceries_a.json
- resources/dialogues/flavor_buy_groceries_b.json
- resources/dialogues/flavor_buy_groceries_c.json
- resources/dialogues/flavor_day_trip_a.json
- resources/dialogues/flavor_day_trip_b.json
- resources/dialogues/flavor_rest_a.json
- resources/dialogues/flavor_rest_b.json
- resources/dialogues/flavor_rest_c.json
- resources/dialogues/flavor_rest_d.json
- resources/dialogues/flavor_rest_e.json
- resources/dialogues/flavor_study_a.json
- resources/dialogues/flavor_study_b.json
- resources/dialogues/flavor_study_c.json
- resources/dialogues/flavor_study_d.json
- resources/dialogues/flavor_study_e.json
- resources/dialogues/flavor_study_wei_a.json
- resources/dialogues/flavor_study_wei_b.json
- resources/dialogues/flavor_study_wei_c.json
- resources/dialogues/flavor_work_a.json
- resources/dialogues/flavor_work_b.json
- resources/dialogues/flavor_work_bookstore_a.json
- resources/dialogues/flavor_work_bookstore_b.json
- resources/dialogues/flavor_work_ramen_a.json
- resources/dialogues/flavor_work_ramen_b.json
- resources/dialogues/river_fisher_clock.json
- resources/dialogues/river_intro.cold.json
- resources/dialogues/street_arrive_day.json
- resources/dialogues/street_arrive_evening.json
- resources/dialogues/street_arrive_map.json
- resources/dialogues/street_arrive_plain.json
- resources/dialogues/street_arrive_weekend.json
- resources/dialogues/street_board_1.json
- resources/dialogues/street_board_chat_a.json
- resources/dialogues/street_board_chat_b.json
- resources/dialogues/street_board_festival.json
- resources/dialogues/street_board_poster.json
- resources/dialogues/street_board_yearend.json
- resources/dialogues/street_butcher_chat_a.json
- resources/dialogues/street_butcher_chat_b.json
- resources/dialogues/street_butcher_deal.json
- resources/dialogues/street_butcher_oldman.json
- resources/dialogues/street_butcher_plain.json
- resources/dialogues/street_clock_1.json
- resources/dialogues/street_clock_after.json
- resources/dialogues/street_clock_chat_a.json
- resources/dialogues/street_clock_chat_b.json
- resources/dialogues/street_clock_light.json
- resources/dialogues/street_clock_tag.json
- resources/dialogues/street_exit_evening.json
- resources/dialogues/street_exit_hook.json
- resources/dialogues/street_old_1.json
- resources/dialogues/street_old_2.json
- resources/dialogues/street_old_3.json
- resources/dialogues/street_old_after.json
- resources/dialogues/street_old_chat_a.json
- resources/dialogues/street_old_chat_b.json
- resources/dialogues/street_old_chat_c.json
- resources/dialogues/street_old_chat_d.json
- resources/dialogues/street_old_chat_e.json
- resources/dialogues/street_old_chat_f.json
- resources/dialogues/street_old_evening_a.json
- resources/dialogues/street_old_evening_b.json
- resources/dialogues/street_old_evening_c.json
- resources/dialogues/street_veg_1.cold.json
- resources/dialogues/street_veg_1.json
- resources/dialogues/street_veg_after.json
- resources/dialogues/street_veg_chat_a.json
- resources/dialogues/street_veg_chat_b.json
- resources/dialogues/street_veg_chat_c.json
- resources/dialogues/street_veg_chat_d.json
- resources/dialogues/street_veg_chat_e.json
- resources/dialogues/street_veg_gift.json
- resources/dialogues/street_veg_oldman.json
- resources/dialogues/talk_sato_oldman.json
- resources/dialogues/investigation_object4.json
- resources/dialogues/investigation_object5.json
- resources/dialogues/investigation_object6.json

### 데이터 (resources) 2개

- resources/missions/board.json
- resources/visuals/visuals.json

### 스크립트 (scripts) 3개

- scripts/visual/procedural_backdrop.gd
- scripts/visual/procedural_marker.gd
- scripts/visual/visual_look.gd

### 도구 (tools) 3개

- tools/season_lint.py
- tools/project_audit.py  (12/14 신규: 프로젝트 전체 정적 점검)
- resources/actions/actions.json  (12/19: 외출 체력 0, day_trip 마음 +6·전용 장면)
- resources/locations/scenes.json  (12/19: 상점가 반복 대화 보상 20개)
- resources/dialogues/day_trip_cold.json, day_trip_warm.json, day_trip_sign.json, day_trip_shop.json  (12/19 신규)
- 삭제: resources/dialogues/flavor_day_trip_a.json, flavor_day_trip_b.json  (프로젝트에서도 지워도 된다)
- tools/dialogue_lint.py, tools/dialogue_lint_rules.json  (12/24 신규: 대사 품질 린트)
- resources/dialogues/street_arrive_evening.cold.json, .hot.json, street_exit_evening.cold.json, .hot.json  (12/24 신규: 상점가 저녁 계절 변형)
- tools/reachability.py  (12/19 신규: 도달 가능성 정적 점검)
- scripts/save_manager.gd  (12/19 개편: 슬롯 3개+자동 저장, .bak, 버전 이관)
- scripts/hub.gd  (12/19 수정: 하루 종료 후 autosave 호출)
- scripts/debug/debug_panel.gd  (12/17 신규: F1 디버그 패널)
- scripts/debug/debug_coverage.gd  (12/17 신규: 재생된 대사 기록)
- scripts/screen_manager.gd  (12/17 수정: 디버그 빌드에서 패널 생성)
- tools/season_lint_ok.txt
- tools/visuals_check.py

## story_pack.zip 밖의 파일 (프로젝트의 같은 파일을 덮어쓰기)

- game_calendar.gd  (계절·기후, variant_keys)
- calendar.json  (seasons, month_tags 추가. 선택)
- dialogue_overlay.gd  (화면 모드 look + 오버레이가 위에 열려 있으면 입력 무시 + text str 처리 + 재생 기록) — 12/17 갱신
- dialogue_box.gd  (12/14 신규: 내레이션 때 본문이 숨겨지지 않게 보호, chars_per_second 0 보호)
- speakers.gd  (12/14 신규: 조건부 alias, 초상 지연 로드·캐시. speakers.json 형식은 파일 상단 주석)

## 사용자가 직접 수정해 반영한 파일 (이 버전이 기준)

- resources/dialogues/street_veg_chat_a.json
- resources/dialogues/street_veg_chat_b.json
- resources/dialogues/street_board_1.json
- resources/dialogues/street_veg_gift.json

## 12/28 흐름 검토 수정 (자세한 내용은 FLOW_REVIEW.md)

- scripts/gamestate.gd, scripts/hub.gd, scripts/locations/location_scene.gd  (activity_time, night trigger, priority, 엔딩 순서)
- scripts/debug/flow_trace.gd (신규), scripts/debug/debug_coverage.gd
- resources/events/week_events.json, dialogues/event_festival_alone.json (신규), talk_mio_1.json, talk_mio_4.json
- tools/time_lint.py (신규)
