extends Node2D

## 허브: 하루를 진행하는 중심 화면.
##
## 역할은 "표시와 요청"이다. 규칙 계산(시간 칸 소모, 효과 적용, 하루 종료 정산)은 GameState가 한다.
##
## 하루의 흐름 (하루 2칸: 낮, 저녁)
##   주 시작 이벤트(새 주) → 하루 시작 이벤트 → 행동 2칸 → 주 종료 이벤트(주의 마지막 날) → 정산(식사·청구·수면) → 다음 날
##
## 행동과 이벤트는 모두 데이터 파일에서 읽는다.
##   행동   : actions.json     (group: 메뉴 탭, visible_if: 보이는 조건, conditions: 실행 조건, dialogues: 상태에 따라 고르는 장면 목록, go_to: 이동할 화면)
##   이벤트 : week_events.json (trigger: week_start, day_start, night, week_end, game_end. chance: 발생 확률, variants: 상태별 장면.
##            priority: 클수록 먼저 (기본 0, 같으면 파일 순서). 같은 trigger에서는 조건에 맞는 하나만 한 번 재생)
##            night = 하루의 마지막 칸이 끝난 뒤, 정산 전. 밤·저녁 장면은 day_start가 아니라 여기에 둔다
##   할 일  : settlement.json  (정착 전에 왼쪽 목록에 표시할 입주 후 할 일)
##   목표   : goals.json       (정착 후에 왼쪽 목록에 표시할 주간 목표. 달성하면 보상을 자동으로 받는다)

## 행동이 성공적으로 끝났을 때 보낸다. 튜토리얼의 "action:..." 단계가 이 신호로 넘어간다
signal action_done(action_id: String)
signal status_idle   # 상태줄이 새 값을 다 따라잡았을 때

# ---- 데이터 파일 경로 (실제 폴더에 맞게 수정) ----
const ACTIONS_PATH: String = "res://resources/actions/actions.json"
const EVENTS_PATH: String = "res://resources/events/week_events.json"
const CHECKLIST_PATH: String = "res://resources/missions/settlement.json"
const TUTORIAL_PATH: String = "res://resources/tutorials/hub_tutorial.json"
const GOALS_PATH: String = "res://resources/missions/goals.json"
const BOARD_PATH: String = "res://resources/missions/board.json"   # 인연·흔적 현황판 데이터 (인물별 이야기 단계, 단서 이름과 힌트)
const ENDING_DIALOGUE: String = "mvp_end"   # 기간이 끝났을 때의 대사

# ---- 상태줄 색 ----
const COLOR_VALUE: Color = Color(0.96, 0.94, 0.9)
const COLOR_DIM: Color = Color(0.62, 0.6, 0.58)
const COLOR_WARN: Color = Color(1.0, 0.45, 0.4)     # 부족할 때
const COLOR_DAY_OFF: Color = Color(1.0, 0.72, 0.45)  # 주말, 공휴일
const COLOR_UP: Color = Color(0.55, 1.0, 0.7)        # 값이 오른 순간
const COLOR_DOWN: Color = Color(1.0, 0.6, 0.5)       # 값이 내린 순간
const LOW_RESOURCE: int = 1                           # 이 값 이하면 경고색
const STATUS_GAP: int = 22                            # 상태줄 칸 사이 간격 (씬의 44는 칸 4개일 때 값)
const STATUS_LEAD_SEC: float = 0.5                    # 값이 바뀐 뒤 첫 칸이 바뀌기까지 기다리는 시간
const STATUS_STEP_SEC: float = 0.6                    # 칸 하나를 바꾼 뒤 다음 칸으로 넘어가기까지
const DAY_CARD_FADE_SEC: float = 0.5                  # 날짜 장면이 나타나고 사라지는 시간
const DAY_CARD_HOLD_SEC: float = 1.3                  # 날짜 장면이 떠 있는 시간
const CHIP_SEC: float = 1.5                          # 증감 표시(+1, -¥1,000)가 떠 있는 시간
const STATUS_ORDER: Array[String] = ["slots", "money", "food", "stamina", "mind", "cond", "date"]   # 바뀌는 순서
const COLOR_PULSE: Color = Color(1.0, 0.95, 0.65)    # 증감이 없는 칸(날짜, 시간, 컨디션)이 바뀐 순간
const BILL_WARN_DAYS: int = 7                         # 청구일까지 이 일수 이하인데 돈이 모자라면 경고
const COLOR_TIER: Dictionary = {                      # 컨디션 등급 -> 글자색
	"good": Color(0.55, 1.0, 0.7),
	"normal": Color(0.96, 0.94, 0.9),
	"tired": Color(1.0, 0.8, 0.5),
	"exhausted": Color(1.0, 0.45, 0.4),
}
const HARUKA_TOTAL: int = 6                          # 하루카의 흔적(단서) 총 개수 (접두사 haruka_)
const GROUPS: Array[Dictionary] = [                   # 행동 메뉴 탭
	{"id": "life", "name": "생활"},
	{"id": "work", "name": "일"},
	{"id": "people", "name": "사람"},
	{"id": "out", "name": "외출"},
]
const RES_NAMES: Dictionary = {"money": "돈", "stamina": "체력", "mind": "마음", "food": "식량"}

# ---- 노드 참조 ----
@onready var status_bar: Control = $UI/StatusBar
@onready var action_menu: Control = $UI/ActionMenu
@onready var bed: Node2D = $World/Interactables/Bed
@onready var tutorial: TutorialOverlay = $UI/Tutorial
@onready var interactables_root: Node = $World/Interactables

@onready var week_label: Label = %WeekLabel
@onready var date_sub_label: Label = get_node_or_null("%DateSubLabel") as Label   # 선택 사항
@onready var money_label: Label = %MoneyLabel
@onready var stamina_label: Label = %StaminaLabel
@onready var mind_label: Label = %MindLabel
@onready var stamina_pips: Label = get_node_or_null("%StaminaPips") as Label   # 선택 사항
@onready var mind_pips: Label = get_node_or_null("%MindPips") as Label         # 선택 사항
@onready var slots_label: Label = %SlotsLabel
@onready var buttons: VBoxContainer = %Buttons
@onready var status_row: HBoxContainer = $UI/StatusBar/Row

# 식량·컨디션 칸은 씬을 고치지 않고 마음 칸을 복제해서 코드로 만든다
var food_label: Label
var food_pips: Label
var cond_label: Label
var cond_pips: Label
@onready var toast_label: Label = %ToastLabel

# 할 일 목록 패널은 선택 사항이다. 씬에 없으면 null이 되고, 목록 표시만 건너뛴다
@onready var checklist_panel: Control = get_node_or_null("UI/ChecklistPanel") as Control
@onready var checklist_label: Label = get_node_or_null("%ChecklistLabel") as Label
@onready var checklist_title: Label = get_node_or_null("UI/ChecklistPanel/Margin/Rows/ChecklistTitle") as Label

# ---- 데이터와 상태 ----
var _actions: Array = []                  # actions.json의 행동 목록
var _events: Array = []                   # week_events.json의 이벤트 목록
var _checklist: Array = []                # settlement.json의 할 일 목록
var _action_buttons: Array[Button] = []   # _actions와 같은 순서의 버튼
var _toast_tween: Tween = null
var _view: Dictionary = {}                # 상태줄에 지금 보이는 값 (칸 이름 -> 값). GameState를 시차를 두고 뒤따라간다
var _status_drawn: bool = false           # 상태줄을 한 번이라도 그렸는가
var _status_busy: bool = false            # 상태줄이 새 값을 따라잡는 중인가
var _screen_ready: bool = false           # 화면 전환이 끝났는가 (끝나기 전에는 상태줄을 바꾸지 않는다)
var _board: Array = []                    # board.json (kind: resident / clue)
var _board_layer: Control = null          # 현황판 (코드로 만든다)
var _board_panel: PanelContainer = null
var _board_text: RichTextLabel = null
var _board_button: Button = null
var _notice_panel: PanelContainer = null  # 호감 알림 띠
var _notice_title: Label = null
var _notice_sub: Label = null
var _notices: Array[Dictionary] = []      # 보여 줄 알림 대기열 {"title", "sub", "big"}
var _notice_busy: bool = false
var _aff_seen: Dictionary = {}            # 인물 id -> 마지막으로 알린 호감도
var _day_card_active: bool = false       # 날짜 전환 장면이 떠 있는가
var _flow_wait: bool = false             # 하루가 넘어가는 중 (정산 ~ 날짜 장면 ~ 상태줄 갱신). 이 동안 행동·침대 입력은 받지 않는다
var _action_lock: bool = false           # 행동 하나가 처리되는 중 (대사가 끝나 다음 처리를 마칠 때까지 다른 행동을 받지 않는다)
var _sleep_dialog: ConfirmationDialog = null
var _flash_tweens: Dictionary = {}        # 칸 이름 -> 변화 강조 트윈
var _goals: Array = []                    # goals.json의 주간 목표
var _group_id: String = "life"            # 지금 열려 있는 메뉴 탭
var _group_buttons: Dictionary = {}       # 탭 id -> 버튼
var _in_goal_check: bool = false          # 목표 보상이 다시 목표 검사를 부르지 않게 하는 문지기


func _ready() -> void:
	# 데이터 파일 읽기 (실패하면 DataFile이 오류를 출력하고 빈 배열을 돌려준다)
	_actions = DataFile.load_array(ACTIONS_PATH)
	_events = DataFile.load_array(EVENTS_PATH)
	_checklist = DataFile.load_array(CHECKLIST_PATH)
	_goals = DataFile.load_array(GOALS_PATH)
	_board = DataFile.load_array(BOARD_PATH)

	_build_group_tabs()
	_build_menu()
	_build_extra_status_boxes()
	# 외출에서 돌아왔다면 나가기 전에 보이던 값에서 출발해, 밖에서 바뀐 값을 시차를 두고 보여 준다
	if ScreenManager.has_meta(&"hub_view"):
		var carried: Variant = ScreenManager.get_meta(&"hub_view")
		ScreenManager.remove_meta(&"hub_view")
		if carried is Dictionary and (carried as Dictionary).size() == STATUS_ORDER.size():
			_view = carried
	GameState.state_changed.connect(_refresh)

	# 방 안의 개체(침대 등)가 눌릴 때를 연결
	for child in interactables_root.get_children():
		var target := child as interactables
		if target:
			target.interacted.connect(_on_interacted)

	# 호감도는 마지막으로 알린 값과 비교해 단계가 오르면 알린다. 외출에서 돌아왔다면 나가기 전 값을 이어받는다
	for entry in _board:
		if str(entry.get("kind", "")) == "resident":
			_aff_seen[str(entry["id"])] = GameState.get_affinity(StringName(str(entry["id"])))
	if ScreenManager.has_meta(&"hub_aff"):
		var carried_aff: Variant = ScreenManager.get_meta(&"hub_aff")
		ScreenManager.remove_meta(&"hub_aff")
		if carried_aff is Dictionary:
			for k in carried_aff:
				_aff_seen[str(k)] = int(carried_aff[k])
	_build_board()
	_build_notice()

	_refresh()

	# 화면 전환이 끝난 뒤에 진행 흐름을 시작한다 (전환 중에는 오버레이를 열 수 없음)
	ScreenManager.screen_changed.connect(_on_screen_shown, CONNECT_ONE_SHOT)


## Tab: 인연·흔적 현황판 (버튼의 포커스 이동보다 먼저 받아야 해서 _input에서 처리한다)
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if _board_available() or _board_layer.visible:
			get_viewport().set_input_as_handled()
			_toggle_board()


func _unhandled_input(event: InputEvent) -> void:
	# Esc: 현황판이 열려 있으면 닫기, 아니면 일시정지 오버레이
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _board_layer.visible:
			_toggle_board()
		else:
			ScreenManager.push_overlay(&"game_pause")
		return
	# 상태줄이 바뀌는 중에 빈 곳을 누르면 바로 최종 값을 보여 준다
	if _status_busy and ((event is InputEventMouseButton and event.pressed) or event.is_action_pressed(&"ui_accept")):
		_snap_status()


# =====================================================================
# 진행 흐름: 진입 → 하루 시작 → (행동 2칸) → 하루 종료
# =====================================================================

## 화면이 완전히 열린 직후에 한 번 호출된다
func _on_screen_shown(_screen_id: StringName) -> void:
	_screen_ready = true
	if not GameState.get_flag(&"hub_tutorial_done", false):
		# 첫 진입: 안내 대사 → 튜토리얼. 끝나면 _resume_flow()로 이어진다
		_begin_onboarding()
	else:
		_resume_flow()


## 허브에 들어올 때마다 GameState를 보고 진행 단계를 복원한다
func _resume_flow() -> void:
	GameState.end_activity()   # 외출에서 돌아왔으면 그 행동의 시간대 고정을 푼다
	if GameState.is_over():
		_finish_game()
		return
	# 시간 칸을 다 쓴 채로 돌아왔다면(외출 등) 하루를 마무리한다
	if GameState.slots_left <= 0:
		_end_day()
		return
	_start_day()


## 하루 시작: 새 주라면 week_start 이벤트를 먼저, 이어서 day_start 이벤트를 재생한다
func _start_day() -> void:
	if not GameState.week_started:
		GameState.mark_week_started()
		_play_event_for("week_start", _play_day_event)
	else:
		_play_day_event()


## day_start 이벤트는 하루에 한 번만 확인한다 (외출에서 돌아와도 다시 재생하지 않는다)
func _play_day_event() -> void:
	if GameState.day_started:
		_refresh()
		return
	GameState.mark_day_started()
	_play_event_for("day_start", _refresh)


## 하루 종료 1단계: 주의 마지막 날이면 week_end 이벤트를 먼저 재생한다 (정산 전 날짜 기준으로 조건 판정)
func _end_day() -> void:
	if _flow_wait:
		return   # 이미 하루가 넘어가는 중
	# 튜토리얼 중에는 이벤트 없이 날짜만 넘긴다 (안내 위에 이벤트 대사가 겹치지 않게)
	if not GameState.get_flag(&"hub_tutorial_done", false):
		GameState.end_day()
		_refresh()
		return
	_flow_wait = true   # 주 종료 이벤트부터 날짜 장면이 끝날 때까지 다른 입력을 막는다
	# 하루를 닫는 순서: week_end(주의 마지막 저녁) -> night(밤) -> 정산과 날짜 장면
	var play_night: Callable = func() -> void: _play_event_for("night", _finish_day)
	if GameState.is_last_day_of_week():
		_play_event_for("week_end", play_night)
	else:
		play_night.call()


## 하루 종료 2단계: 정산 -> 날짜 장면 -> 상태줄 갱신 -> 다음 날 시작. 지연은 이 전환에서만 일어난다
func _finish_day() -> void:
	var summary: Dictionary = GameState.end_day()
	FlowTrace.note("day_end", str(int(summary["ended_day"])), "-> day %d" % int(summary["new_day"]))
	_flow_wait = true
	if not GameState.is_over():
		await _play_day_card()   # 검은 화면에 새 날짜를 보여 준 뒤, 걷히면 상태줄이 바뀐다
	_show_toast(_summary_text(summary), 3.2)
	await _wait_status_idle()
	_flow_wait = false
	if GameState.is_over():
		_finish_game()
	else:
		SaveManager.autosave()   # 새 날이 시작되기 직전의 상태를 자동 저장한다 (저장할 수 없는 상황이면 조용히 건너뜀)
		_start_day()


## 날짜 전환 장면: 페이드 인 -> "12월 6일 (일)" -> 페이드 아웃. 누르면 빠르게 넘어간다
func _play_day_card() -> void:
	var cal: Dictionary = GameState.get_calendar()   # 주차(week)는 GameState가 더한다
	var kind: String = str(cal["holiday"]) if cal["holiday"] != "" else ("주말" if cal["is_weekend"] else "평일")
	_day_card_active = true

	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.modulate.a = 0.0
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var date_label := Label.new()
	date_label.text = "%d월 %d일 (%s)" % [cal["month"], cal["day"], cal["weekday_name"]]
	date_label.add_theme_font_size_override("font_size", 64)
	date_label.add_theme_color_override("font_color", COLOR_DAY_OFF if bool(cal["is_day_off"]) else COLOR_VALUE)
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(date_label)
	var sub_label := Label.new()
	sub_label.text = "%d주차 · %s" % [cal["week"], kind]
	sub_label.add_theme_font_size_override("font_size", 22)
	sub_label.add_theme_color_override("font_color", COLOR_DIM)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub_label)

	var tween: Tween = create_tween()
	tween.tween_property(root, "modulate:a", 1.0, DAY_CARD_FADE_SEC)
	tween.tween_interval(DAY_CARD_HOLD_SEC)
	tween.tween_property(root, "modulate:a", 0.0, DAY_CARD_FADE_SEC)
	root.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			tween.set_speed_scale(8.0))
	await tween.finished
	layer.queue_free()
	await get_tree().create_timer(0.3).timeout   # 걷힌 뒤 잠깐 두었다가 상태줄이 바뀌기 시작한다
	_day_card_active = false


## 하루 정산 결과를 한 줄 알림으로 만든다
func _summary_text(summary: Dictionary) -> String:
	var parts: PackedStringArray = []
	var meal: Dictionary = summary["meal"]
	match str(meal["kind"]):
		"home":
			parts.append("집에서 식사했다 (식량 -%d)" % GameState.MEAL_PER_DAY)
		"konbini":
			parts.append("식량이 없어 도시락을 샀다 (-¥%s)" % _with_commas(int(meal["cost"])))
		_:
			parts.append("끼니를 걸렀다")
	var bill: Dictionary = summary["bill"]
	if bool(bill["due"]):
		if int(bill["unpaid"]) > 0:
			parts.append("월세·관리비 미납 ¥%s (낸 금액 ¥%s)" % [_with_commas(int(bill["unpaid"])), _with_commas(int(bill["paid"]))])
		else:
			parts.append("월세·관리비 ¥%s 납부" % _with_commas(int(bill["paid"])))
	if bool(summary["sleep"]["oversleep"]):
		parts.append("지쳐서 늦잠을 잤다")
	return "하루가 지났다. " + " · ".join(parts)


## 기간 종료: game_end 이벤트 → 마무리 대사 → 시작 화면
func _finish_game() -> void:
	_refresh()
	_play_event_for("game_end", _show_ending)


func _show_ending() -> void:
	_play_chain(_ending_chain(), _return_to_title)


## 엔딩 장면 목록: 하루카의 흔적 → 가장 가까워진 사람 → 생활(월세) → 마무리
func _ending_chain() -> Array:
	# 시간 순서: 마지막 날 아침·새벽(유대) -> 28일째 저녁(하루카의 귀환과 노인 후속) -> 하루를 닫는 정산(생활)
	var ids: Array = []
	for person in ["mio", "ken", "wei", "sato"]:
		if GameState.get_affinity(StringName(person)) >= 7:
			ids.append("end_bond_" + person)
			break
	var clue_id: String = "end_clue_none"
	if GameState.check([{"type": "clue_count_min", "prefix": "haruka_", "value": 5}]):
		clue_id = "end_clue_full"
	elif GameState.check([{"type": "clue_count_min", "prefix": "haruka_", "value": 3}]):
		clue_id = "end_clue_partial"
	ids.append(clue_id)
	# 상점가 노인 이야기로 이어지는 떡밥: 하루카가 돌아온 엔딩에서만, 귀환 장면 바로 뒤에 (대화가 끊기지 않게)
	if clue_id == "end_clue_full" and bool(GameState.get_flag(&"oldman_hook", false)):
		ids.append("end_oldman_hook")
	ids.append("end_life_overdue" if bool(GameState.get_flag(&"bill_overdue", false)) else "end_life_ok")
	ids.append(ENDING_DIALOGUE)
	return ids


## 대사를 차례로 재생하고, 모두 끝나면 on_done을 부른다 (열 수 없는 대사는 건너뛴다)
func _play_chain(ids: Array, on_done: Callable) -> void:
	if ids.is_empty():
		on_done.call()
		return
	var rest: Array = ids.slice(1)
	FlowTrace.note("ending", str(ids[0]))
	var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": str(ids[0])})
	if overlay == null:
		_play_chain(rest, on_done)
		return
	overlay.connect(&"finished", func() -> void: _play_chain(rest, on_done), CONNECT_ONE_SHOT)


func _return_to_title() -> void:
	ScreenManager.show_screen(&"startscreen")


# =====================================================================
# 이벤트: 트리거 시점마다 조건에 맞는 첫 번째 하나만 재생한다
# =====================================================================

## trigger(week_start, day_start, week_end, game_end)에 맞는 이벤트를 찾아 재생하고, 끝나면 on_done을 부른다.
## 재생할 이벤트가 없으면 곧바로 on_done을 부른다.
func _play_event_for(trigger: String, on_done: Callable) -> void:
	var event: Dictionary = _find_event(trigger)
	if event.is_empty():
		on_done.call()
		return

	# 보기 전에 먼저 기록한다. 도중에 종료되어도 같은 이벤트가 반복되지 않게 하기 위해서다
	FlowTrace.note("event:" + trigger, str(event.get("id", "")), "dialogue=" + str(event.get("dialogue", "")))
	GameState.mark_event_seen(StringName(str(event.get("id", ""))))

	# variants: 능력치 같은 지금 상태에 따라 대사와 추가 효과가 달라지는 이벤트 (조건에 맞는 첫 번째)
	var variant: Dictionary = GameState.pick_scene(event.get("variants", []))
	var effects: Array = []
	var base_effects: Variant = event.get("effects", [])
	if base_effects is Array:
		effects.append_array(base_effects)
	var variant_effects: Variant = variant.get("effects", [])
	if variant_effects is Array:
		effects.append_array(variant_effects)
	var dialogue_id: String = str(variant.get("id", event.get("dialogue", "")))

	# 효과는 대사가 끝난 뒤에 적용하고, 그 다음에 on_done을 부른다
	var finish: Callable = func() -> void:
		if not effects.is_empty():
			GameState.apply(effects)
		on_done.call()

	if dialogue_id == "":
		finish.call()
		return

	var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": dialogue_id})
	if overlay == null:
		finish.call()   # 오버레이를 열 수 없는 상황이면 대사 없이 진행한다
		return
	overlay.connect(&"finished", finish, CONNECT_ONE_SHOT)


## 이벤트 목록에서 trigger가 같고, 아직 안 봤고, 조건을 통과하는 이벤트 하나를 돌려준다.
## 후보는 priority가 큰 순서(같으면 파일 순서)로 chance를 굴려, 터진 첫 번째를 고른다
func _find_event(trigger: String) -> Dictionary:
	var candidates: Array = []
	for i in range(_events.size()):
		var entry: Variant = _events[i]
		if not (entry is Dictionary):
			continue
		var event: Dictionary = entry
		if str(event.get("trigger", "")) != trigger:
			continue
		if GameState.has_seen_event(StringName(str(event.get("id", "")))):
			continue
		if not GameState.check(event.get("conditions", [])):
			continue
		candidates.append({"priority": int(event.get("priority", 0)), "index": i, "event": event})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["priority"] != b["priority"]:
			return a["priority"] > b["priority"]
		return a["index"] < b["index"])
	for candidate in candidates:
		var picked: Dictionary = candidate["event"]
		# chance가 있는 사건은 조건이 맞는 날마다 굴려서, 터지지 않으면 다음 기회가 온다
		if randf() >= float(picked.get("chance", 1.0)):
			continue
		return picked
	return {}


# =====================================================================
# 행동 메뉴
# =====================================================================

## 행동 목록으로 버튼을 만든다 (보임·활성 상태는 _refresh가 정한다)
func _build_menu() -> void:
	for action in _actions:
		var button := Button.new()
		button.text = str(action.get("name", action.get("id", "?")))
		button.custom_minimum_size = Vector2(220, 48)
		button.pressed.connect(_on_action_pressed.bind(action))
		buttons.add_child(button)
		_action_buttons.append(button)


## 행동 버튼을 눌렀을 때
func _on_action_pressed(action: Dictionary) -> void:
	if _flow_wait or _action_lock:
		return
	_snap_status()   # 앞 행동의 표시가 남아 있으면 먼저 끝낸다
	# 장면은 행동 전의 상태로 고른다 (행동이 올리는 호감도 때문에 단계가 건너뛰어지지 않게)
	var scene: Dictionary = _pick_action_scene(action)
	var result: Dictionary = GameState.do_action(action)
	if not result["ok"]:
		_show_toast(str(result["reason"]))
		return
	_action_lock = true

	var dialogue_id: String = str(action.get("dialogue", ""))
	if not scene.is_empty():
		GameState.mark_scene_seen(scene)
		var scene_effects: Variant = scene.get("effects", [])
		if scene_effects is Array and not scene_effects.is_empty():
			GameState.apply(scene_effects)
		dialogue_id = str(scene.get("id", dialogue_id))
	# 연결된 장면이 하나도 없으면 짧은 한두 줄(flavor)을 보여 준다. 눌렀다는 것을 알리는 용도라 효과는 없다
	if dialogue_id == "":
		dialogue_id = _pick_flavor(action)

	FlowTrace.note("action", str(action.get("id", "")), "dialogue=" + dialogue_id)
	# 행동에 연결된 대사가 있으면 먼저 재생하고, 끝난 뒤에 다음 처리를 한다
	if dialogue_id != "":
		var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": dialogue_id})
		if overlay != null:
			overlay.connect(&"finished", _after_action.bind(action), CONNECT_ONE_SHOT)
			return

	_after_action(action)


## actions.json의 dialogues(장면 목록)에서 지금 상태에 맞는 장면을 고른다. 없으면 빈 사전
func _pick_action_scene(action: Dictionary) -> Dictionary:
	var entries: Variant = action.get("dialogues", [])
	if not (entries is Array) or entries.is_empty():
		return {}
	return GameState.pick_scene(entries, float(action.get("random_chance", 1.0)))


## actions.json의 flavor(짧은 한두 줄 목록)에서 지금 상태에 맞는 것을 고른다. 없으면 빈 문자열
func _pick_flavor(action: Dictionary) -> String:
	var entries: Variant = action.get("flavor", [])
	if not (entries is Array) or entries.is_empty():
		return ""
	return str(GameState.pick_scene(entries).get("id", ""))


## 행동(과 대사)이 끝난 뒤의 처리: 화면 이동 또는 슬롯 소진 확인
func _after_action(action: Dictionary) -> void:
	_action_lock = false
	if str(action.get("go_to", "")) == "":
		GameState.end_activity()   # 외출이 아니면 대사가 끝난 지금 시간대 고정을 푼다 (외출은 돌아올 때 푼다)
	# 행동이 대사까지 끝난 뒤에 알린다. 튜토리얼이 이 신호로 다음 단계로 간다
	action_done.emit(str(action.get("id", "")))
	var go_to: String = str(action.get("go_to", ""))
	# 이동이 있는 행동(외출): 기다리지 않고 바로 화면을 바꾼다. 돌아오면 _resume_flow가 상태를 복원하고,
	# 상태줄은 나가기 전에 보이던 값에서 시작해 밖에서 바뀐 값을 보여 준다
	if go_to != "":
		ScreenManager.set_meta(&"hub_view", _view.duplicate(true))
		ScreenManager.set_meta(&"hub_aff", _aff_seen.duplicate())
		ScreenManager.show_screen(StringName(go_to))
		return

	# 시간 칸을 다 썼다면 하루를 마무리한다
	if GameState.slots_left <= 0:
		_end_day()
	else:
		_refresh()


## 방 안의 개체를 눌렀을 때
func _on_interacted(_target: interactables, interaction_id: StringName) -> void:
	match interaction_id:
		&"hub_bed":
			_try_sleep()
		_:
			# 그 밖의 개체는 대사 파일 이름 = interaction_id
			ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": interaction_id})


# =====================================================================
# 화면 갱신
# =====================================================================

## 상태줄, 행동 버튼, 할 일 목록을 현재 GameState에 맞게 갱신한다
func _refresh() -> void:
	_check_goals()
	_check_bonds()
	_refresh_status_bar()
	if _board_button != null:
		_board_button.visible = bool(GameState.get_flag(&"hub_tutorial_done", false))
	if _board_layer != null and _board_layer.visible:
		_board_text.text = _board_bbcode()

	# 1단계: 보이는 행동과 할 수 있는 행동을 탭별로 센다
	var shown: Array[bool] = []
	var group_visible: Dictionary = {}
	var group_ready: Dictionary = {}
	var verdicts: Array[Dictionary] = []
	for action in _actions:
		var visible_now: bool = GameState.check(action.get("visible_if", []))
		var group: String = str(action.get("group", "life"))
		var verdict: Dictionary = GameState.can_do_action(action) if visible_now else {}
		shown.append(visible_now)
		verdicts.append(verdict)
		if visible_now:
			group_visible[group] = int(group_visible.get(group, 0)) + 1
			if verdict["ok"]:
				group_ready[group] = int(group_ready.get(group, 0)) + 1

	# 열린 탭이 비었으면 보이는 행동이 있는 첫 탭으로 옮긴다
	if int(group_visible.get(_group_id, 0)) == 0:
		for g in GROUPS:
			if int(group_visible.get(g["id"], 0)) > 0:
				_group_id = str(g["id"])
				break
	for g in GROUPS:
		var tab: Button = _group_buttons[g["id"]]
		tab.visible = int(group_visible.get(g["id"], 0)) > 0
		tab.button_pressed = (g["id"] == _group_id)
		var ready_count: int = int(group_ready.get(g["id"], 0))
		tab.text = "%s·%d" % [g["name"], ready_count] if ready_count > 0 else str(g["name"])

	# 2단계: 열린 탭의 버튼만 보여 준다. 슬롯이나 조건이 부족하면 비활성화하고 이유를 보여 준다
	for i in range(_actions.size()):
		var action: Dictionary = _actions[i]
		var button: Button = _action_buttons[i]
		button.visible = shown[i] and str(action.get("group", "life")) == _group_id
		if not shown[i]:
			continue
		var verdict: Dictionary = verdicts[i]
		var plan: Dictionary = verdict["plan"]
		button.disabled = not verdict["ok"]
		var label: String = str(action.get("name", action.get("id", "?")))
		if int(plan["slot_cost"]) > 1:
			label += " · %d칸" % int(plan["slot_cost"])
		button.text = label if verdict["ok"] else "%s (%s)" % [label, verdict["reason"]]
		button.tooltip_text = _action_tooltip(plan, str(verdict["reason"]))

	_refresh_checklist()


## 메뉴 위쪽의 탭 줄을 만든다 (버튼 목록 바로 위에 끼워 넣는다)
func _build_group_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for g in GROUPS:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(0, 32)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 15)
		tab.text = str(g["name"])
		tab.pressed.connect(_on_group_pressed.bind(str(g["id"])))
		row.add_child(tab)
		_group_buttons[g["id"]] = tab
	var parent: Node = buttons.get_parent()
	parent.add_child(row)
	parent.move_child(row, buttons.get_index())


func _on_group_pressed(group_id: String) -> void:
	_group_id = group_id
	_refresh()


# =====================================================================
# 주간 목표
# =====================================================================

## 목표는 정착을 마친 뒤(settled 플래그)부터 판정한다. 달성하는 순간 보상을 받는다
func _check_goals() -> void:
	if _in_goal_check or not bool(GameState.get_flag(&"settled", false)):
		return
	_in_goal_check = true
	var done_names: PackedStringArray = []
	for goal in _goals:
		if not (goal is Dictionary) or not _goal_active(goal) or _goal_done(goal):
			continue
		if not GameState.check(goal.get("conditions", [])):
			continue
		GameState.set_flag(_goal_flag(goal))
		GameState.apply(goal.get("rewards", []))
		done_names.append(str(goal.get("name", "?")))
	_in_goal_check = false
	if not done_names.is_empty():
		_show_toast("목표 달성: " + ", ".join(done_names), 3.0)


func _goal_flag(goal: Dictionary) -> StringName:
	return StringName("goal_" + str(goal.get("id", "")))


func _goal_done(goal: Dictionary) -> bool:
	return bool(GameState.get_flag(_goal_flag(goal), false))


## 이번 주에 보이는 목표인가 (week: [시작 주, 끝 주])
func _goal_active(goal: Dictionary) -> bool:
	var span: Variant = goal.get("week", [1, 9999])
	if not (span is Array) or span.size() < 2:
		return true
	return GameState.week >= int(span[0]) and GameState.week <= int(span[1])


## 목표의 진행도 문구. 첫 번째 count_min 조건을 기준으로 "(2/3)" 형태로 만든다
func _goal_progress(goal: Dictionary) -> String:
	for cond in goal.get("conditions", []):
		if cond is Dictionary and str(cond.get("type", "")) == "count_min":
			var target: int = int(cond.get("value", 1))
			var current: int = GameState.get_count(str(cond.get("key", "")), str(cond.get("scope", "total")))
			return " (%d/%d)" % [mini(current, target), target]
	return ""


## 상단 상태줄을 GameState에 맞춘다 (값은 바로 바뀌지 않고 아래의 시차 갱신을 거친다)
func _refresh_status_bar() -> void:
	_sync_status()


# =====================================================================
# 상태줄의 시차 갱신
#   GameState는 이미 새 값이다. 화면에 보이는 값(_view)이 그 뒤를 칸 하나씩 따라간다.
#   순서: 시간 -> 돈 -> 식량 -> 체력 -> 마음 -> 컨디션 -> 날짜.  바뀐 칸마다 증감(+1, -¥1,000)이 잠깐 떠오른다.
#   화면 전환이 끝나기 전과 대사 창이 열려 있는 동안은 기다렸다가, 닫히면 보여 준다.
# =====================================================================

## 현재 GameState에서 상태줄에 필요한 값을 칸별로 모은다
func _snapshot() -> Dictionary:
	var cal: Dictionary = GameState.get_calendar()
	var bill: Dictionary = GameState.get_bill_status()
	var cond: Dictionary = GameState.get_condition()
	var bill_risk: bool = not bool(bill["affordable"]) and int(bill["days_left"]) <= BILL_WARN_DAYS
	var kind: String = str(cal["holiday"]) if cal["holiday"] != "" else ("주말" if cal["is_weekend"] else "평일")
	var days_left: int = maxi(GameState.TOTAL_DAYS - GameState.day + 1, 0)
	return {
		"slots": {"left": GameState.slots_left, "time": str(cal["time_name"])},
		"money": {"v": GameState.get_resource(&"money"), "risk": bill_risk},
		"food": {"v": GameState.get_resource(&"food"), "hunger": GameState.hunger},
		"stamina": {"v": GameState.get_resource(&"stamina")},
		"mind": {"v": GameState.get_resource(&"mind")},
		"cond": {"id": str(cond["id"]), "name": str(cond["name"]), "mult": float(cond["xp_mult"])},
		"date": {
			"text": "%d월 %d일 %s요일" % [cal["month"], cal["day"], cal["weekday_name"]],
			"off": bool(cal["is_day_off"]),
			"sub": "%d주차 · %s · 남은 %d일 · 청구 D-%d ¥%s" % [
				cal["week"], kind, days_left, bill["days_left"], _with_commas(int(bill["amount"]))],
			"warn": bill_risk,
		},
	}


## state_changed마다 불린다. 처음에는 바로 그리고, 이후에는 차이가 있으면 시차 갱신을 시작한다
func _sync_status() -> void:
	var target: Dictionary = _snapshot()
	if not _status_drawn:
		_status_drawn = true
		if _view.is_empty():
			_view = target
		_render_all(_view)
	if _status_busy:
		return   # 진행 중인 갱신이 매번 최신 값을 다시 읽는다
	if _next_changed(target) != "":
		_run_status_steps()


## 아직 화면에 반영되지 않은 첫 칸의 이름. 모두 같으면 빈 문자열
func _next_changed(target: Dictionary) -> String:
	for key in STATUS_ORDER:
		if (_view[key] as Dictionary).hash() != (target[key] as Dictionary).hash():
			return key
	return ""


func _run_status_steps() -> void:
	_status_busy = true
	await get_tree().create_timer(STATUS_LEAD_SEC).timeout
	while is_inside_tree():
		while _status_blocked():
			await get_tree().process_frame
			if not is_inside_tree():
				return
		var target: Dictionary = _snapshot()
		var key: String = _next_changed(target)
		if key == "":
			break
		_advance_status(key, target)
		await get_tree().create_timer(STATUS_STEP_SEC).timeout
	_status_busy = false
	status_idle.emit()


func _status_blocked() -> bool:
	return not _screen_ready or _day_card_active or ScreenManager.has_any_overlay()


## 기다림 없이 지금 값을 바로 보여 준다 (다음 행동을 누르거나 빈 곳을 눌렀을 때)
func _snap_status() -> void:
	if _view.is_empty():
		return
	_view = _snapshot()
	_render_all(_view)


func _wait_status_idle() -> void:
	while _status_busy:
		await status_idle


## 한 칸을 새 값으로 바꾸고 증감을 보여 준다
func _advance_status(key: String, target: Dictionary) -> void:
	var old: Dictionary = _view[key]
	var now: Dictionary = target[key]
	_view[key] = now
	_render_group(key, now)
	var label: Label = _status_label(key)
	var delta: int = int(now.get("v", 0)) - int(old.get("v", 0))
	if delta != 0:
		_show_chip(label, delta, key == "money")
		_pulse(key, [label], COLOR_UP if delta > 0 else COLOR_DOWN)
	elif key == "date":
		_pulse(key, [week_label, date_sub_label], COLOR_PULSE)
	elif key == "slots" or key == "cond":
		_pulse(key, [label], COLOR_PULSE)


func _status_label(key: String) -> Label:
	match key:
		"slots":
			return slots_label
		"money":
			return money_label
		"food":
			return food_label
		"stamina":
			return stamina_label
		"mind":
			return mind_label
		"cond":
			return cond_label
	return week_label


func _render_all(view: Dictionary) -> void:
	for key in STATUS_ORDER:
		_render_group(key, view[key])


## 한 칸의 글자와 색을 그린다 (값은 인자로 받은 것만 쓴다. GameState를 직접 읽지 않는다)
func _render_group(key: String, g: Dictionary) -> void:
	match key:
		"slots":
			var left: int = int(g["left"])
			slots_label.text = "%s  %s" % [g["time"], "●".repeat(left) + "○".repeat(maxi(GameState.SLOTS_PER_DAY - left, 0))]
		"money":
			money_label.text = "¥" + _with_commas(int(g["v"]))
			_tint(money_label, COLOR_WARN if bool(g["risk"]) else COLOR_VALUE)
		"food":
			var food: int = int(g["v"])
			food_label.text = str(food)
			_tint(food_label, COLOR_WARN if food <= LOW_RESOURCE else COLOR_VALUE)
			food_pips.text = ("굶은 지 %d일" % int(g["hunger"])) if int(g["hunger"]) > 0 else ""
			_tint(food_pips, COLOR_WARN)
		"stamina":
			_render_pips(stamina_label, stamina_pips, &"stamina", int(g["v"]))
		"mind":
			_render_pips(mind_label, mind_pips, &"mind", int(g["v"]))
		"cond":
			cond_label.text = str(g["name"])
			_tint(cond_label, COLOR_TIER.get(str(g["id"]), COLOR_VALUE))
			cond_pips.text = "효율 x%.2f" % float(g["mult"])
			_tint(cond_pips, COLOR_DIM)
		"date":
			week_label.text = str(g["text"])
			_tint(week_label, COLOR_DAY_OFF if bool(g["off"]) else COLOR_VALUE)
			if date_sub_label != null:
				date_sub_label.text = str(g["sub"])
				_tint(date_sub_label, COLOR_WARN if bool(g["warn"]) else (COLOR_DAY_OFF if bool(g["off"]) else COLOR_DIM))


## 숫자 + 칸 표시(●●●○○). 낮으면 경고색
func _render_pips(value_label: Label, pips_label: Label, res_name: StringName, value: int) -> void:
	var max_value: int = int(GameState.RESOURCE_DEFS[res_name]["max"])
	value_label.text = str(value)
	_tint(value_label, COLOR_WARN if value <= LOW_RESOURCE else COLOR_VALUE)
	if pips_label != null:
		pips_label.text = "●".repeat(value) + "○".repeat(maxi(max_value - value, 0))
		_tint(pips_label, COLOR_WARN if value <= LOW_RESOURCE else COLOR_DIM)


## 값 아래에 증감(+1, -¥1,000)을 띄웠다가 사라지게 한다. 줄의 배치에 영향을 주지 않는다
func _show_chip(label: Label, delta: int, is_money: bool) -> void:
	var chip := Label.new()
	var amount: String = _with_commas(absi(delta)) if is_money else str(absi(delta))
	chip.text = ("+" if delta > 0 else "-") + ("¥" if is_money else "") + amount
	chip.add_theme_color_override("font_color", COLOR_UP if delta > 0 else COLOR_DOWN)
	chip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	chip.add_theme_constant_override("outline_size", 5)
	chip.add_theme_font_size_override("font_size", 20)
	chip.top_level = true
	chip.z_index = 100
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_child(chip)
	var home: Vector2 = Vector2(label.global_position.x, status_bar.global_position.y + status_bar.size.y + 2.0)
	chip.global_position = home
	var tween: Tween = chip.create_tween()
	tween.set_parallel(true)
	tween.tween_property(chip, "global_position:y", home.y + 14.0, CHIP_SEC).set_ease(Tween.EASE_OUT)
	tween.tween_property(chip, "modulate:a", 0.0, CHIP_SEC * 0.4).set_delay(CHIP_SEC * 0.6)
	tween.chain().tween_callback(chip.queue_free)


## 마음 칸을 복제해 식량·컨디션 칸을 만든다 (캡션, 값, 보조 글자 순서의 자식 3개 구조를 따른다)
func _build_extra_status_boxes() -> void:
	# 칸이 6개로 늘었으므로 간격을 좁히고, 날짜 글자는 넘치면 잘리게 해서 줄 전체가 화면 폭을 넘지 않게 한다
	status_row.add_theme_constant_override("separation", STATUS_GAP)
	week_label.clip_text = true
	if date_sub_label != null:
		date_sub_label.clip_text = true
	var template: Control = status_row.get_node("MindBox") as Control
	var food_box: Control = _clone_status_box(template, "FoodBox", "식량(끼)", template.get_index() + 1)
	food_label = food_box.get_child(1) as Label
	food_pips = food_box.get_child(2) as Label
	var cond_box: Control = _clone_status_box(template, "ConditionBox", "컨디션", template.get_index() + 2)
	cond_label = cond_box.get_child(1) as Label
	cond_pips = cond_box.get_child(2) as Label


func _clone_status_box(template: Control, box_name: String, caption: String, index: int) -> Control:
	var box: Control = template.duplicate() as Control
	box.name = box_name
	for child in box.get_children():
		child.unique_name_in_owner = false   # 복제본은 owner가 없으므로 고유 이름을 끈다
	(box.get_child(0) as Label).text = caption
	(box.get_child(1) as Label).text = "0"
	(box.get_child(2) as Label).text = ""
	box.custom_minimum_size = Vector2(84, 0)
	status_row.add_child(box)
	status_row.move_child(box, index)
	return box


## 행동 툴팁: 이유, 소모·획득, 지금 상태의 보정 사유
func _action_tooltip(plan: Dictionary, reason: String) -> String:
	var lines: PackedStringArray = []
	if reason != "":
		lines.append(reason)
	var costs: PackedStringArray = ["시간 %d칸" % int(plan["slot_cost"])]
	var gains: PackedStringArray = []
	for eff in plan["effects"]:
		if str(eff.get("type", "")) != "resource":
			continue
		var res_name: String = str(eff.get("name", ""))
		var res_label: String = str(RES_NAMES.get(res_name, res_name))
		var delta: int = int(eff.get("delta", 0))
		var amount: String = _with_commas(absi(delta)) if res_name == "money" else str(absi(delta))
		if delta < 0:
			costs.append("%s -%s" % [res_label, amount])
		elif delta > 0:
			gains.append("%s +%s" % [res_label, amount])
	lines.append("소모: " + ", ".join(costs))
	if not gains.is_empty():
		lines.append("얻음: " + ", ".join(gains))
	for note in plan["notes"]:
		lines.append("· " + str(note))
	return "\n".join(lines)


func _tint(label: Label, color: Color) -> void:
	label.add_theme_color_override("font_color", color)


## 바뀐 순간에만 잠깐 색을 입혔다가 돌아온다
func _pulse(key: String, labels: Array, color: Color) -> void:
	if _flash_tweens.has(key) and _flash_tweens[key] is Tween:
		(_flash_tweens[key] as Tween).kill()
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	for item in labels:
		var target := item as Label
		if target == null:
			continue
		target.modulate = color
		tween.tween_property(target, "modulate", Color.WHITE, 0.8)
	_flash_tweens[key] = tween


## 1234567 -> "1,234,567"
func _with_commas(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out


## 왼쪽 목록. 정착 전에는 입주 후 할 일, 정착 후에는 이번 주 목표(끝낸 일은 체크 표시)
func _refresh_checklist() -> void:
	if checklist_label == null:
		return
	var lines: PackedStringArray = []
	if bool(GameState.get_flag(&"settled", false)) and not _goals.is_empty():
		var total: int = 0
		var finished: int = 0
		for goal in _goals:
			if not (goal is Dictionary) or not _goal_active(goal):
				continue
			total += 1
			var done: bool = _goal_done(goal)
			finished += 1 if done else 0
			lines.append(("☑ " if done else "☐ ") + str(goal.get("name", "?")) + ("" if done else _goal_progress(goal)))
		if checklist_title != null:
			checklist_title.text = "이번 주 목표 %d/%d" % [finished, total]
		if bool(GameState.get_flag(&"heard_haruka", false)):
			var found: int = 0
			for clue_id in GameState.clues:
				if str(clue_id).begins_with("haruka_"):
					found += 1
			lines.append("")
			lines.append("◇ 하루카의 흔적 %d/%d" % [found, HARUKA_TOTAL])
	else:
		if checklist_title != null:
			checklist_title.text = "입주 후 할 일"
		for item in _checklist:
			var done_item: bool = bool(GameState.get_flag(StringName(str(item.get("flag", ""))), false))
			var line: String = ("☑ " if done_item else "☐ ") + str(item.get("name", "?"))
			var note: String = str(item.get("note", ""))
			if note != "" and not done_item:
				line += " (%s)" % note   # 마감 같은 부가 설명은 끝내기 전까지만 표시
			lines.append(line)
	checklist_label.text = "\n".join(lines)


## 화면 위쪽에 잠깐 떴다 사라지는 알림
func _show_toast(message: String, seconds: float = 1.8) -> void:
	toast_label.text = message
	toast_label.modulate.a = 1.0
	toast_label.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(toast_label.hide)


# =====================================================================
# 첫 진입 안내와 튜토리얼
# =====================================================================

## 안내 대사를 보여 주고, 끝나면 튜토리얼을 시작한다
func _begin_onboarding() -> void:
	var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": "hub_intro"})
	if overlay != null:
		overlay.connect(&"finished", _start_tutorial, CONNECT_ONE_SHOT)
	else:
		_start_tutorial()


func _start_tutorial() -> void:
	var steps: Array = DataFile.load_array(TUTORIAL_PATH)
	if steps.is_empty():
		_on_tutorial_finished()   # 단계 파일이 없으면 튜토리얼 없이 진행
		return
	action_done.connect(tutorial.notify_action)
	tutorial.finished.connect(_on_tutorial_finished, CONNECT_ONE_SHOT)
	tutorial.begin(steps, _tutorial_targets())


## 튜토리얼이 끝나면 완료 표시를 남기고 일반 진행 흐름으로 이어간다
func _on_tutorial_finished() -> void:
	if action_done.is_connected(tutorial.notify_action):
		action_done.disconnect(tutorial.notify_action)
	GameState.set_flag(&"hub_tutorial_done")
	_resume_flow()


## 튜토리얼이 강조할 대상: 키 → 화면 영역을 돌려주는 함수
func _tutorial_targets() -> Dictionary:
	var targets: Dictionary = {
		"status_bar": _rect_status_bar,
		"slots": _rect_slots,
		"action_menu": _rect_action_menu,
		"bed": _rect_bed,
	}
	# 할 일 목록 패널이 씬에 있을 때만 강조 대상으로 등록한다
	if checklist_panel != null:
		targets["checklist"] = _rect_checklist
	return targets


func _rect_status_bar() -> Rect2:
	return status_bar.get_global_rect()

func _rect_slots() -> Rect2:
	return slots_label.get_global_rect()

func _rect_action_menu() -> Rect2:
	return action_menu.get_global_rect()

func _rect_checklist() -> Rect2:
	return checklist_panel.get_global_rect()

func _rect_bed() -> Rect2:
	return Rect2(bed.global_position - Vector2(50.0, 50.0), Vector2(100.0, 100.0))


# =====================================================================
# 인연과 흔적: 호감 단계 알림, 현황판 (Tab)
#   데이터는 board.json. resident는 이야기 단계(steps: 필요한 호감, 장면 id, 추가 조건), clue는 이름과 힌트.
#   이야기를 "봤다"는 판정은 장면의 once 기록(seen_scene_<id>)을 쓴다.
# =====================================================================

const COLOR_HEX_DIM: String = "#9e9a94"
const COLOR_HEX_UP: String = "#8cffb3"
const COLOR_HEX_WARN: String = "#ffb36b"
const NOTICE_HOLD_SEC: float = 2.2


## 이야기 단계(steps) 중 이미 본 것의 수
func _stories_seen(entry: Dictionary) -> int:
	var seen: int = 0
	for step in entry.get("steps", []):
		for scene_id in step.get("scenes", []):
			if bool(GameState.get_flag(StringName("seen_scene_" + str(scene_id)), false)):
				seen += 1
				break
	return seen


## 다음에 볼 이야기: {"step", "need"(필요한 추가 호감), "blocked"(막고 있는 이유. 없으면 빈 문자열)}. 모두 봤으면 빈 사전
func _next_story(entry: Dictionary) -> Dictionary:
	var steps: Array = entry.get("steps", [])
	var index: int = _stories_seen(entry)
	if index >= steps.size():
		return {}
	var step: Dictionary = steps[index]
	var affinity: int = GameState.get_affinity(StringName(str(entry["id"])))
	var blocked: String = ""
	for need in step.get("needs", []):
		if not GameState.check([need.get("cond", {})]):
			blocked = str(need.get("hint", ""))
			break
	return {"step": step, "need": maxi(int(step.get("affinity", 0)) - affinity, 0), "blocked": blocked}


## "다음: ..." 한 줄
func _next_story_text(entry: Dictionary) -> String:
	var next: Dictionary = _next_story(entry)
	if next.is_empty():
		return "모든 이야기를 봤다"
	if int(next["need"]) > 0:
		return "%s까지 호감 %d 더" % [next["step"].get("label", "다음 이야기"), int(next["need"])]
	if str(next["blocked"]) != "":
		return str(next["blocked"])
	return "지금 이야기할 수 있다 (%s)" % entry.get("where", "")


## state_changed마다 호감도가 오른 인물을 찾아 알림을 쌓는다
func _check_bonds() -> void:
	for entry in _board:
		if str(entry.get("kind", "")) != "resident":
			continue
		var id: String = str(entry["id"])
		var now: int = GameState.get_affinity(StringName(id))
		var before: int = int(_aff_seen.get(id, now))
		_aff_seen[id] = now
		if now <= before:
			continue
		var crossed: bool = false
		for step in entry.get("steps", []):
			var need: int = int(step.get("affinity", 0))
			if need > 0 and before < need and now >= need:
				crossed = true
		var who: String = str(entry.get("name", id))
		_notices.append({
			"title": ("♥ %s와의 거리가 가까워졌다" % who) if crossed else ("♥ %s 호감 +%d" % [who, now - before]),
			"sub": _next_story_text(entry),
			"big": crossed,
		})
	if not _notices.is_empty():
		_run_notices()


func _run_notices() -> void:
	if _notice_busy:
		return
	_notice_busy = true
	while not _notices.is_empty():
		# 대사 창, 날짜 장면, 상태줄이 끝난 뒤에 보여 준다
		while _status_blocked() or _status_busy:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		var notice: Dictionary = _notices.pop_front()
		_notice_title.text = str(notice["title"])
		_notice_title.add_theme_color_override("font_color", COLOR_UP if bool(notice["big"]) else COLOR_VALUE)
		_notice_title.add_theme_font_size_override("font_size", 24 if bool(notice["big"]) else 18)
		_notice_sub.text = str(notice["sub"])
		_notice_panel.modulate.a = 0.0
		_notice_panel.visible = true
		var tween: Tween = create_tween()
		tween.tween_property(_notice_panel, "modulate:a", 1.0, 0.25)
		tween.tween_interval(NOTICE_HOLD_SEC if bool(notice["big"]) else NOTICE_HOLD_SEC * 0.6)
		tween.tween_property(_notice_panel, "modulate:a", 0.0, 0.3)
		await tween.finished
		_notice_panel.visible = false
	_notice_busy = false


func _build_notice() -> void:
	_notice_panel = PanelContainer.new()
	_notice_panel.set_anchors_preset(Control.PRESET_CENTER_TOP, false)
	_notice_panel.offset_left = -230.0
	_notice_panel.offset_right = 230.0
	_notice_panel.offset_top = 170.0
	_notice_panel.offset_bottom = 170.0
	_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_panel.visible = false
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_notice_panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	margin.add_child(rows)
	_notice_title = Label.new()
	_notice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_notice_title)
	_notice_sub = Label.new()
	_notice_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_sub.add_theme_font_size_override("font_size", 15)
	_notice_sub.add_theme_color_override("font_color", COLOR_DIM)
	rows.add_child(_notice_sub)
	$UI.add_child(_notice_panel)


func _board_available() -> bool:
	return bool(GameState.get_flag(&"hub_tutorial_done", false)) and not ScreenManager.has_any_overlay() \
		and not _day_card_active and not _flow_wait


func _toggle_board() -> void:
	_board_layer.visible = not _board_layer.visible
	if _board_layer.visible:
		_board_text.text = _board_bbcode()


func _build_board() -> void:
	_board_button = Button.new()
	_board_button.text = "인연·흔적  [Tab]"
	_board_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT, false)
	_board_button.offset_left = 24.0
	_board_button.offset_top = -64.0
	_board_button.offset_right = 214.0
	_board_button.offset_bottom = -24.0
	_board_button.visible = false
	_board_button.focus_mode = Control.FOCUS_NONE
	_board_button.pressed.connect(func() -> void:
		if _board_available():
			_toggle_board())
	$UI.add_child(_board_button)

	_board_layer = Control.new()
	_board_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_board_layer.visible = false
	# 바깥을 왼쪽 클릭했을 때만 닫는다 (마우스 휠도 버튼 이벤트라서, 거르지 않으면 스크롤하다 닫힌다)
	_board_layer.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and not _board_panel.get_global_rect().has_point(event.global_position):
			_toggle_board())
	$UI.add_child(_board_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_layer.add_child(dim)

	var panel := PanelContainer.new()
	_board_panel = panel
	panel.mouse_filter = Control.MOUSE_FILTER_STOP   # 안쪽 클릭이 바깥 판정으로 새지 않게
	panel.set_anchors_preset(Control.PRESET_CENTER, false)
	panel.offset_left = -380.0
	panel.offset_right = 380.0
	panel.offset_top = -280.0
	panel.offset_bottom = 280.0
	_board_layer.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	margin.add_child(rows)
	var title := Label.new()
	title.text = "인연 · 흔적"
	title.add_theme_font_size_override("font_size", 26)
	rows.add_child(title)
	_board_text = RichTextLabel.new()
	_board_text.bbcode_enabled = true
	_board_text.scroll_active = true
	_board_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_text.custom_minimum_size = Vector2(0, 420)
	rows.add_child(_board_text)
	var hint := Label.new()
	hint.text = "Tab / Esc / 바깥을 눌러 닫기"
	hint.add_theme_color_override("font_color", COLOR_DIM)
	rows.add_child(hint)


## 현황판 본문 (BBCode)
func _board_bbcode() -> String:
	var out: PackedStringArray = []
	out.append("[b]인연[/b]")
	for entry in _board:
		if str(entry.get("kind", "")) == "resident":
			out.append(_resident_bbcode(entry))
	out.append("")
	out.append("[b]하루카의 흔적[/b]")
	if not bool(GameState.get_flag(&"heard_haruka", false)):
		out.append("  [color=%s]아직 아무것도 알지 못한다.[/color]" % COLOR_HEX_DIM)
	else:
		var found: int = 0
		var lines: PackedStringArray = []
		for entry in _board:
			if str(entry.get("kind", "")) != "clue":
				continue
			if GameState.has_clue(StringName(str(entry["id"]))):
				found += 1
				lines.append("  [color=%s]◆[/color] %s" % [COLOR_HEX_UP, entry.get("title", "?")])
			else:
				lines.append("  ◇ [color=%s]???   %s[/color]" % [COLOR_HEX_DIM, entry.get("hint", "")])
		out.append("  %d / %d" % [found, HARUKA_TOTAL])
		out.append_array(lines)
	return "\n".join(out)


func _resident_bbcode(entry: Dictionary) -> String:
	var who: String = str(entry.get("name", "?"))
	if not bool(GameState.get_flag(StringName(str(entry.get("met_flag", ""))), false)):
		return "\n  [b]？？？[/b]  [color=%s]아직 만나지 못했다[/color]" % COLOR_HEX_DIM
	var steps: Array = entry.get("steps", [])
	var cap: int = int(steps[steps.size() - 1].get("affinity", 6)) if not steps.is_empty() else 6
	var affinity: int = mini(GameState.get_affinity(StringName(str(entry["id"]))), cap)
	var hearts: String = "♥".repeat(affinity) + "♡".repeat(cap - affinity)
	var next: Dictionary = _next_story(entry)
	var next_color: String = COLOR_HEX_UP if (not next.is_empty() and int(next["need"]) == 0 and str(next["blocked"]) == "") else COLOR_HEX_WARN
	if next.is_empty():
		next_color = COLOR_HEX_DIM
	return "\n  [b]%s[/b]  [color=%s]%s[/color]  이야기 %d/%d   [color=%s](%s)[/color]\n      [color=%s]%s[/color]" % [
		who, COLOR_HEX_UP, hearts, _stories_seen(entry), steps.size(), COLOR_HEX_DIM, entry.get("where", ""),
		next_color, _next_story_text(entry)]


# =====================================================================
# 침대: 저녁의 마지막 칸을 쉬고 일찍 잔다 (수면 보너스). 튜토리얼 밖에서는 조건이 있다
# =====================================================================

## 지금 잘 수 없는 이유. 잘 수 있으면 빈 문자열
func _sleep_block_reason() -> String:
	if not GameState.day_started:
		return "아직 하루가 시작되지 않았다"
	if GameState.get_time_index() < GameState.SLOTS_PER_DAY - 1:
		return "아직 잘 시간이 아니다. 저녁에 쉴 수 있다"
	return ""


func _try_sleep() -> void:
	if _flow_wait or _action_lock or ScreenManager.has_any_overlay():
		return
	if not GameState.get_flag(&"hub_tutorial_done", false):
		_snap_status()
		_end_day()   # 튜토리얼에서는 안내대로 바로 넘긴다
		return
	var reason: String = _sleep_block_reason()
	if reason != "":
		_show_toast(reason)
		return
	if _sleep_dialog == null:
		_sleep_dialog = ConfirmationDialog.new()
		_sleep_dialog.title = "잠자리"
		_sleep_dialog.ok_button_text = "잔다"
		_sleep_dialog.cancel_button_text = "아직"
		_sleep_dialog.confirmed.connect(_on_sleep_confirmed)
		add_child(_sleep_dialog)
	_sleep_dialog.dialog_text = "오늘은 이만 잘까요?\n남은 시간 %d칸을 쉬고, 일찍 잔 만큼 체력이 더 돌아옵니다." % GameState.slots_left
	_sleep_dialog.popup_centered()


func _on_sleep_confirmed() -> void:
	if _flow_wait or _action_lock or _sleep_block_reason() != "":
		return
	_snap_status()
	_end_day()
