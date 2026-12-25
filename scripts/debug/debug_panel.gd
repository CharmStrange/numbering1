class_name DebugPanel
extends CanvasLayer

# 디버그 빌드 전용 패널. F1로 열고 닫는다 (ScreenManager가 디버그 빌드에서만 만든다).
# 탭: 상태(날짜·자원) / 기록(플래그·단서·호감도) / 대사(재생·미재생 목록·장면표 판정)
# 날짜 이동은 정산(식사·청구·수면) 없이 값만 바꾼다. 정산까지 보려면 [하루 끝내기]를 쓴다.

const SCENES_PATH: String = "res://resources/locations/scenes.json"
const ACTIONS_PATH: String = "res://resources/actions/actions.json"

var _root: PanelContainer
var _status: RichTextLabel
var _records: RichTextLabel
var _output: RichTextLabel
var _day_spin: SpinBox
var _flag_edit: LineEdit
var _clue_edit: LineEdit
var _aff_edit: LineEdit
var _dialogue_edit: LineEdit
var _group_edit: LineEdit


func _ready() -> void:
	layer = 128   # 화면 전환 페이드(TransitionLayer, 100)보다 위
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	GameState.state_changed.connect(_refresh)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		get_viewport().set_input_as_handled()
		_root.visible = not _root.visible
		if _root.visible:
			_refresh()


# ---------- 화면 만들기 ----------

func _build() -> void:
	_root = PanelContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_root.offset_left = -460.0
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var tabs := TabContainer.new()
	_root.add_child(tabs)
	tabs.add_child(_build_state_tab())
	tabs.add_child(_build_records_tab())
	tabs.add_child(_build_dialogue_tab())
	tabs.set_tab_title(0, "상태")
	tabs.set_tab_title(1, "기록")
	tabs.set_tab_title(2, "대사")


func _build_state_tab() -> Control:
	var box := VBoxContainer.new()
	_status = _make_text(150)
	box.add_child(_status)

	_day_spin = SpinBox.new()
	_day_spin.min_value = 1
	_day_spin.max_value = GameState.TOTAL_DAYS
	_day_spin.value = GameState.day
	box.add_child(_row([_day_spin, _button("날짜 이동", func() -> void: _jump_day(int(_day_spin.value)))]))
	box.add_child(_row([
		_button("슬롯 채우기", _fill_slots),
		_button("하루 끝내기", _end_day),
		_button("화면 다시 불러오기", _reload_screen),
	]))

	for key in GameState.RESOURCE_DEFS.keys():
		var steps: Array = [1000, 10000] if key == &"money" else [1]
		var controls: Array = [_label(str(key))]
		for step in steps:
			controls.append(_button("-%d" % step, _change_resource.bind(key, -step)))
			controls.append(_button("+%d" % step, _change_resource.bind(key, step)))
		box.add_child(_row(controls))
	return box


func _build_records_tab() -> Control:
	var box := VBoxContainer.new()
	_flag_edit = _line("플래그 이름")
	box.add_child(_flag_edit)
	box.add_child(_row([
		_button("참", func() -> void: _set_flag(true)),
		_button("거짓", func() -> void: _set_flag(false)),
		_button("지우기", _erase_flag),
	]))
	_clue_edit = _line("단서 id")
	box.add_child(_row([_clue_edit, _button("추가", _add_clue)]))
	_aff_edit = _line("호감도 인물 id")
	box.add_child(_row([
		_aff_edit,
		_button("-1", _change_affinity.bind(-1)),
		_button("+1", _change_affinity.bind(1)),
	]))
	_records = _make_text(360)
	box.add_child(_records)
	return box


func _build_dialogue_tab() -> Control:
	var box := VBoxContainer.new()
	_dialogue_edit = _line("대사 id (확장자 제외)")
	box.add_child(_row([_dialogue_edit, _button("재생", _play_dialogue)]))
	_group_edit = _line("장소 상호작용 id 또는 행동 id")
	box.add_child(_row([_group_edit, _button("장면표 판정", _explain_group)]))
	box.add_child(_row([
		_button("미재생 대사 목록", _show_unplayed),
		_button("기록 지우기", _clear_coverage),
	]))
	_output = _make_text(430)
	box.add_child(_output)
	return box


func _make_text(height: float) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.custom_minimum_size = Vector2(0, height)
	label.selection_enabled = true
	return label


func _line(placeholder: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return edit


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(70, 0)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


func _row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	for item in items:
		row.add_child(item)
	return row


# ---------- 상태 ----------

func _refresh() -> void:
	if not _root.visible:
		return
	var calendar: Dictionary = GameState.get_calendar()
	_status.text = "[b]%d일째[/b] (%d주차) · 남은 칸 %d · 화면 %s\n%s\n자원 %s\n호감도 %s\n행동 최근: %s" % [
		GameState.day, GameState.week, GameState.slots_left, str(ScreenManager.current_screen_id),
		str(calendar), str(GameState.resources), str(GameState.affinity), str(GameState.recent_actions)]
	_day_spin.set_value_no_signal(GameState.day)

	var flag_keys: Array = GameState.flags.keys()
	flag_keys.sort()
	var clue_keys: Array = GameState.clues.keys()
	clue_keys.sort()
	_records.text = "[b]플래그 %d개[/b]\n%s\n\n[b]단서 %d개[/b]\n%s" % [
		flag_keys.size(), _join_flags(flag_keys), clue_keys.size(), ", ".join(clue_keys.map(func(k: Variant) -> String: return str(k)))]


func _join_flags(keys: Array) -> String:
	var parts: Array[String] = []
	for key in keys:
		parts.append("%s=%s" % [str(key), str(GameState.flags[key])])
	return ", ".join(parts)


func _jump_day(target: int) -> void:
	target = clampi(target, 1, GameState.TOTAL_DAYS)
	var old_week: int = GameState.week
	GameState.day = target
	GameState.slots_left = GameState.SLOTS_PER_DAY
	GameState.day_started = false
	if GameState.week != old_week:
		GameState.week_started = false
	GameState.counts_day.clear()
	GameState.day_changed.emit(GameState.day)
	GameState.slots_changed.emit(GameState.slots_left)
	GameState.state_changed.emit()
	_reload_screen()


func _fill_slots() -> void:
	GameState.slots_left = GameState.SLOTS_PER_DAY
	GameState.slots_changed.emit(GameState.slots_left)
	GameState.state_changed.emit()


func _end_day() -> void:
	GameState.end_day()
	_reload_screen()


func _reload_screen() -> void:
	if ScreenManager.current_screen_id == &"":
		return
	ScreenManager.show_screen(ScreenManager.current_screen_id, ScreenManager.current_params, true)


func _change_resource(key: StringName, delta: int) -> void:
	GameState.change_resource(key, delta)


# ---------- 기록 ----------

func _set_flag(value: bool) -> void:
	var key: String = _flag_edit.text.strip_edges()
	if key != "":
		GameState.set_flag(StringName(key), value)


func _erase_flag() -> void:
	var key: String = _flag_edit.text.strip_edges()
	if key != "" and GameState.flags.erase(StringName(key)):
		GameState.state_changed.emit()


func _add_clue() -> void:
	var key: String = _clue_edit.text.strip_edges()
	if key != "":
		GameState.add_clue(StringName(key))


func _change_affinity(delta: int) -> void:
	var key: String = _aff_edit.text.strip_edges()
	if key != "":
		GameState.change_affinity(StringName(key), delta)


# ---------- 대사 ----------

func _play_dialogue() -> void:
	var id: String = _dialogue_edit.text.strip_edges()
	if id == "":
		return
	if ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": id, "debug": true}) == null:
		_output.text = "[color=#e08060]재생하지 못했습니다 (전환 중이거나 오버레이 표가 없음)[/color]"


func _show_unplayed() -> void:
	var ids: Array[String] = DebugCoverage.unplayed()
	var total: int = DebugCoverage.all_dialogue_ids().size()
	_output.text = "[b]한 번도 재생되지 않은 대사 %d / %d[/b]\n%s" % [ids.size(), total, "\n".join(ids)]
	print("DebugCoverage: 미재생 %d / %d\n%s" % [ids.size(), total, "\n".join(ids)])


func _clear_coverage() -> void:
	DebugCoverage.clear()
	_output.text = "재생 기록을 지웠습니다."


# 장면표(scenes.json의 장소 id, 또는 actions.json의 행동 id)의 항목마다 지금 상태에서 뽑히는지 보여 준다.
# pick_scene과 같은 규칙: 위에서부터, 조건이 맞는 첫 '고정' 항목이 이기고, 고정이 없을 때만 random 항목 중 하나를 뽑는다.
func _explain_group() -> void:
	var key: String = _group_edit.text.strip_edges()
	var sections: Array = _sections_for(key)
	if sections.is_empty():
		_output.text = "[color=#e08060]'%s'를 scenes.json 장소 id나 actions.json 행동 id에서 찾지 못했습니다.[/color]" % key
		return
	var text: String = ""
	for section in sections:
		text += "[b]%s[/b]\n" % section["title"]
		text += _explain_entries(section["entries"]) + "\n"
	_output.text = text


func _sections_for(key: String) -> Array:
	var scenes: Variant = _load_json(SCENES_PATH)
	if scenes is Dictionary and scenes.has(key):
		var group: Variant = scenes[key]
		if group is Dictionary and group.get("scenes") is Array:
			return [{"title": "scenes.json · %s" % key, "entries": group["scenes"]}]
	var actions: Variant = _load_json(ACTIONS_PATH)
	if actions is Array:
		for action in actions:
			if action is Dictionary and str(action.get("id", "")) == key:
				var result: Array = []
				for field in ["dialogues", "flavor"]:
					if action.get(field) is Array and not (action[field] as Array).is_empty():
						result.append({"title": "actions.json · %s · %s" % [key, field], "entries": action[field]})
				return result
	return []


func _explain_entries(entries: Array) -> String:
	var statuses: Array = []   # 항목마다 {"id", "ok", "reason", "random"}
	var chosen: int = -1
	for i in entries.size():
		if not (entries[i] is Dictionary):
			continue
		var entry: Dictionary = entries[i]
		var reason: String = ""
		if bool(entry.get("once", false)) and bool(GameState.get_flag(GameState._scene_flag(entry), false)):
			reason = "once 소진"
		else:
			var cooldown: int = int(entry.get("cooldown_days", 0))
			var last: int = int(GameState.get_flag(GameState._scene_last_flag(entry), -999999))
			if cooldown > 0 and GameState.day - last < cooldown:
				reason = "쿨다운 %d일 남음" % (cooldown - (GameState.day - last))
			elif not GameState.check(entry.get("if", [])):
				reason = "조건 불일치"
		var is_random: bool = bool(entry.get("random", false))
		statuses.append({"id": str(entry.get("id", "?")), "ok": reason == "", "reason": reason, "random": is_random})
		if reason == "" and not is_random and chosen == -1:
			chosen = statuses.size() - 1

	var lines: Array[String] = []
	for i in statuses.size():
		var s: Dictionary = statuses[i]
		var kind: String = "random" if s["random"] else "고정"
		if not s["ok"]:
			lines.append("[color=#888888]✗ %s (%s) — %s[/color]" % [s["id"], kind, s["reason"]])
		elif chosen == -1 or i == chosen:
			var mark: String = "◀ 선택됨" if i == chosen else "후보"
			lines.append("[color=#70c070]✓ %s (%s) %s[/color]" % [s["id"], kind, mark])
		elif i < chosen and s["random"]:
			lines.append("[color=#c0a040]△ %s (random) — 앞쪽 고정 항목이 이겨서 안 나옴[/color]" % s["id"])
		else:
			lines.append("[color=#c0a040]△ %s (%s) — 위 항목에 가려짐[/color]" % [s["id"], kind])
	if chosen == -1:
		var pool: int = statuses.filter(func(s: Dictionary) -> bool: return s["ok"] and s["random"]).size()
		lines.append("→ 고정 항목 없음: random 후보 %d개 중 하나%s" % [pool, "" if pool > 0 else " (없으면 기본 대사)"])
	return "\n".join(lines)


func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
