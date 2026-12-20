extends Node

signal screen_changed(id: StringName)
signal overlay_opened(id: StringName)
signal overlay_closed(id: StringName)

const FADE_TIME: float = 0.25

# 화면 표: id -> 씬 경로 (실제 파일 위치로 수정)
const SCREENS: Dictionary = {
	&"startscreen": "res://scenes/screens/start_screen.tscn",
	
	&"hub": "res://scenes/screens/hub.tscn",
	
	&"opening": "res://scenes/opening.tscn",
	
	&"world1": "res://scenes/locations/world1.tscn",
	
	&"world2": "res://scenes/locations/world2.tscn",
	
	&"world3": "res://scenes/locations/world3.tscn",
	
	&"contract": "res://scenes/screens/contract.tscn",
	
	&"investigation":"res://scenes/locations/investigation.tscn",
	
	&"register_office": "res://scenes/locations/register_office.tscn",
	
	&"insurance_office": "res://scenes/locations/insurance_office.tscn",
	
	&"post_office": "res://scenes/locations/post_office.tscn",
	
	&"convenience_store": "res://scenes/locations/convenience_store.tscn",
	
	&"ramen_shop": "res://scenes/locations/ramen_shop.tscn",
	
	&"used_bookstore": "res://scenes/locations/used_bookstore.tscn",

	&"temple": "res://scenes/locations/temple.tscn",

	&"riverside": "res://scenes/locations/riverside.tscn",
	
	&"dialogue_scene": "res://scenes/overlays/dialogue_overlay.tscn",
}

# 오버레이 표: id -> 경로, 열 때 게임을 멈출지 여부
const OVERLAYS: Dictionary = {
	&"dialogue_overlay": {"path": "res://scenes/overlays/dialogue_overlay.tscn", "pause": true},
	&"setting": {"path": "res://scenes/overlays/setting.tscn", "pause": true}, # 일단 지금은 설정 화면만
	&"game_pause": {"path": "res://scenes/overlays/game_pause.tscn", "pause": true},
}

var current_screen_id: StringName = &""
var current_params: Dictionary = {}

var _screen_layer: Node
var _overlay_layer: CanvasLayer
var _fade: ColorRect

var _current_screen: Node = null
var _overlay_stack: Array[Dictionary] = []   # {"node", "id", "pause"}
var _is_transitioning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_validate_paths()
	# 디버그 빌드에서만 F1 디버그 패널을 만든다 (export한 게임에는 들어가지 않는다)
	if OS.is_debug_build():
		add_child.call_deferred(DebugPanel.new())   # 모든 autoload(GameState 포함)가 준비된 뒤에 붙인다

# Main이 _ready()에서 한 번 호출
func register_main(screen_layer: Node, overlay_layer: CanvasLayer, fade: ColorRect) -> void:
	_screen_layer = screen_layer
	_overlay_layer = overlay_layer
	_fade = fade
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


# before_build: 옛 화면이 사라진 뒤, 새 화면을 만들기 전에 한 번 실행 (로드/스킵의 상태 교체용)
# 곧 해제될 노드(옛 화면, 오버레이)의 함수는 넘기지 말 것
func show_screen(id: StringName, params: Dictionary = {}, instant: bool = false, before_build: Callable = Callable()) -> void:
	if _screen_layer == null:
		push_warning("ScreenManager: Main이 등록되지 않았습니다.")
		return
	if _is_transitioning:
		return
	if not SCREENS.has(id):
		push_error("ScreenManager: 알 수 없는 화면 id: %s" % id)
		return
	var path: String = SCREENS[id]
	if not ResourceLoader.exists(path):
		push_error("ScreenManager: 씬 파일이 없습니다: %s" % path)
		return

	_is_transitioning = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP

	if not instant:
		await _fade_to(1.0)

	_close_all_overlays()

	# 옛 화면이 완전히 사라진 뒤에 새 화면을 만든다 (마우스 모드 꼬임 방지)
	if is_instance_valid(_current_screen):
		var old: Node = _current_screen
		_current_screen = null
		old.queue_free()
		await old.tree_exited

	if before_build.is_valid():
		before_build.call()
	# 마우스를 잡는 화면은 자기 _ready()에서 다시 잡는다
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	current_screen_id = id
	current_params = params.duplicate(true)

	var screen: Node = (load(path) as PackedScene).instantiate()
	if screen.has_method("setup"):
		screen.call("setup", params)
	_screen_layer.add_child(screen)
	_current_screen = screen

	if not instant:
		await _fade_to(0.0)

	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
	screen_changed.emit(id)
	# 화면의 _ready()는 전환 중에 실행되어 show_screen/push_overlay가 거부된다.
	# 진입 직후의 전환이나 대화는 화면의 on_entered()에 넣는다
	if is_instance_valid(screen) and screen == _current_screen and screen.has_method("on_entered"):
		screen.call("on_entered")


func is_transitioning() -> bool:
	return _is_transitioning


## 열려 있는 오버레이가 하나라도 있는가 (허브 상태줄이 대사 창 뒤에서 바뀌지 않게 기다릴 때 쓴다)
func has_any_overlay() -> bool:
	return not _overlay_stack.is_empty()


func has_overlay(id: StringName) -> bool:
	return _overlay_stack.any(func(entry: Dictionary) -> bool: return entry["id"] == id)


func push_overlay(id: StringName, params: Dictionary = {}) -> Node:
	if _overlay_layer == null:
		push_warning("ScreenManager: Main이 등록되지 않았습니다.")
		return null
	if _is_transitioning:
		return null
	if not OVERLAYS.has(id):
		push_error("ScreenManager: 알 수 없는 오버레이 id: %s" % id)
		return null

	var info: Dictionary = OVERLAYS[id]
	var path: String = info["path"]
	if not ResourceLoader.exists(path):
		push_error("ScreenManager: 씬 파일이 없습니다: %s" % path)
		return null

	var overlay: Node = (load(path) as PackedScene).instantiate() #
	if overlay.has_method("setup"):
		overlay.call("setup", params)
	_overlay_layer.add_child(overlay)
	_overlay_stack.append({"node": overlay, "id": id, "pause": info["pause"]})
	_update_pause()
	overlay_opened.emit(id)
	return overlay

# pop_overlay()는 인자 없이 호출하면 항상 최상단 오버레이를 제거 
# 현재 대화 흐름에서는 대체로 문제가 없지만, 중첩 오버레이나 지연 호출이 많아지면 원래 닫으려던 노드가 아닌 다른 오버레이가 제거될 가능성이 있음
# 오버레이가 스스로 닫히는 구조를 확장할 때는 대상 노드를 식별하도록 설계하는 것이 좋음

# 오버레이 종료와 시그널 호출 순서
# ScreenManager.pop_overlay() 직후 finished.emit()을 호출 
# 오버레이 제거가 지연되는지 즉시 수행되는지에 따라 안전성이 달라짐
# 즉시 해제 방식이라면 시그널 발생을 제거 이전으로 옮기거나, ScreenManager에서 제거와 완료 알림의 책임을 일관되게 관리

func pop_overlay(target: Node = null) -> void:
	if _overlay_stack.is_empty():
		return

	var index: int = _overlay_stack.size() - 1
	if target != null:
		index = -1
		for i in range(_overlay_stack.size()):
			if _overlay_stack[i]["node"] == target:
				index = i
				break
		if index == -1:
			return

	var entry: Dictionary = _overlay_stack[index]
	_overlay_stack.remove_at(index)
	var node: Node = entry["node"]
	if is_instance_valid(node):
		node.queue_free()
	_update_pause()
	overlay_closed.emit(entry["id"])


func _close_all_overlays() -> void:
	while not _overlay_stack.is_empty():
		pop_overlay()


# 프로젝트 전체에서 일시 정지를 ScreenManager만 관리하도록 통일하는 것이 가장 간단
# 다른 시스템에서도 일시 정지가 필요하다면, 기존 일시 정지 상태를 보존하거나 별도의 일시 정지 원인 관리 시스템을 두는 편이 안전
func _update_pause() -> void:
	var should_pause: bool = false
	for entry in _overlay_stack:
		if entry["pause"]:
			should_pause = true
	get_tree().paused = should_pause


func _fade_to(alpha: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, FADE_TIME)
	await tween.finished


# 시작할 때 표의 경로가 실제로 존재하는지 검사 (오타 조기 발견)
func _validate_paths() -> void:
	for id in SCREENS:
		if not ResourceLoader.exists(SCREENS[id]):
			push_error("ScreenManager: 화면 '%s' 경로 없음: %s" % [id, SCREENS[id]])
			
	for id in OVERLAYS:
		if not ResourceLoader.exists(OVERLAYS[id]["path"]):
			push_error("ScreenManager: 오버레이 '%s' 경로 없음: %s" % [id, OVERLAYS[id]["path"]])
