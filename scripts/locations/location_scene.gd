extends Node2D

# 한 장소(씬)의 상호작용 흐름을 인스펙터 값으로 정하는 공용 스크립트.
# 씬의 World 노드에 붙이고 아래 값을 Inspector에서 설정한다.

@export var exit_id: StringName = &""         # 이 상호작용의 대사가 끝나면 장면을 떠난다
@export var next_screen: StringName = &""     # 떠날 때 이동할 화면 id
@export var intro_dialogue: String = ""       # 화면이 열리면 한 번 자동 재생할 대사 (선택)

# 도착 장면: 장면표의 이 키에서 방문할 때마다 상태에 맞는 장면을 고른다 (선택. 지정하면 intro_dialogue보다 우선).
# once 장면과 조건 장면은 항상 나오고, random 장면은 intro_random_chance의 확률로만 나온다
@export var intro_key: StringName = &""
@export var intro_random_chance: float = 1.0

# exit_id 대사가 끝나면 세울 완료 플래그. settlement.json의 flag와 같은 이름이어야 목록에 체크된다
@export var done_flag: StringName = &""

# 배경과 시각 규칙. 둘 다 비워 두면 씬에 놓인 것을 그대로 쓴다.
# background: 배경 그림 (나중에 그림이 생기면 여기에 끼우면 된다. 코드 수정 없음)
# look_id: visuals.json의 프로필 id. 비우면 현재 화면 id를 쓴다. 프로필이 없으면 아무것도 바꾸지 않는다
@export var background: Texture2D
@export var look_id: StringName = &""

# 장소별 장면표: 상호작용 id -> {"scenes": [장면...]}. 장면 형식은 GameState.pick_scene 참고.
# 맞는 장면이 있으면 그 장면의 대사와 효과(단서 등)를 쓰고, 없으면 interaction_id 이름의 대사를 재생한다
const SCENES_PATH: String = "res://resources/locations/scenes.json"

static var _scene_table: Dictionary = {}
static var _scene_table_loaded: bool = false

@onready var interactables_root: Node = $Interactables


func _ready() -> void:
	for child in interactables_root.get_children():
		var target := child as interactables
		if target:
			target.interacted.connect(_on_interacted)

	_apply_look()

	if intro_key != &"":
		ScreenManager.screen_changed.connect(_play_arrival, CONNECT_ONE_SHOT)
	elif intro_dialogue != "" and not GameState.get_flag(_intro_flag(), false):
		# 화면 전환이 끝난 뒤에 재생한다 (전환 중에는 오버레이를 열 수 없음)
		ScreenManager.screen_changed.connect(_play_intro, CONNECT_ONE_SHOT)


## 이 장소의 배경과 표시를 정한다. 장소가 열릴 때 한 번만 호출한다
## 순서: background(그림) > 프로필의 texture(그림 경로) > 절차적 배경
func _apply_look() -> void:
	var id: String = String(look_id) if look_id != &"" else String(ScreenManager.current_screen_id)
	var look: Dictionary = VisualLook.resolve(id)
	var tint: Color = look.get("modulate", Color.WHITE)

	var tex: Texture2D = background
	if tex == null:
		var path: String = str(look.get("texture", ""))
		if path != "" and ResourceLoader.exists(path):
			tex = load(path) as Texture2D

	if tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.z_index = -100
		sprite.modulate = tint
		sprite.scale = get_viewport_rect().size / tex.get_size()
		add_child(sprite)
		move_child(sprite, 0)
	elif not look.is_empty():
		var backdrop := ProceduralBackdrop.new()
		backdrop.setup(look)
		add_child(backdrop)
		move_child(backdrop, 0)

	if look.is_empty() and tex == null:
		return
	# 씬에 임시로 깔아 둔 ColorRect 배경은 새 배경에 가려지지 않게 숨긴다
	var placeholder := get_node_or_null("Background") as ColorRect
	if placeholder != null:
		placeholder.visible = false
	if look.is_empty():
		return
	_apply_markers(look)


## 상호작용 대상의 임시 그림(Sprite2D) 대신 절차적 표시와 간판 글자를 붙인다
func _apply_markers(look: Dictionary) -> void:
	var cfg: Variant = look.get("marker", {})
	if not (cfg is Dictionary) or (cfg as Dictionary).is_empty():
		return
	var colors: Dictionary = look.get("colors", {})
	var accent: Color = colors.get("accent", Color.WHITE)
	var ink: Color = Color.WHITE   # 글자는 외곽선이 있어 흰색이 배경과 상관없이 읽힌다
	var signs: Variant = look.get("signs", {})
	var show_signs: bool = bool(look.get("show_signs", false)) and signs is Dictionary
	for child in interactables_root.get_children():
		var target := child as interactables
		if target == null:
			continue
		if bool((cfg as Dictionary).get("hide_sprites", true)):
			for sub in target.get_children():
				if sub is Sprite2D:
					(sub as Sprite2D).visible = false
		var glyph: String = ""
		if show_signs:
			glyph = str((signs as Dictionary).get(str(target.interaction_id), ""))
		var marker := ProceduralMarker.new()
		marker.setup(accent, float((cfg as Dictionary).get("radius", 15)), glyph, ink)
		target.add_child(marker)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		ScreenManager.push_overlay(&"game_pause")


func _intro_flag() -> StringName:
	return StringName("intro_" + intro_dialogue)


func _play_intro(_screen_id: StringName) -> void:
	GameState.set_flag(_intro_flag())
	ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": intro_dialogue})


func _play_arrival(_screen_id: StringName) -> void:
	var scene: Dictionary = GameState.pick_scene(_scene_entries(intro_key), intro_random_chance)
	if scene.is_empty():
		return
	FlowTrace.note("arrival", str(intro_key), "scene=" + str(scene.get("id", "")))
	var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": str(scene.get("id", ""))})
	if overlay == null:
		return
	overlay.connect(&"finished", _on_arrival_finished.bind(scene), CONNECT_ONE_SHOT)


func _on_arrival_finished(scene: Dictionary) -> void:
	GameState.mark_scene_seen(scene)
	var effects: Variant = scene.get("effects", [])
	if effects is Array and not effects.is_empty():
		GameState.apply(effects)


func _on_interacted(target: interactables, interaction_id: StringName) -> void:
	# 선행 상호작용 전이면 안내 대사만 재생한다 (조사 기록과 장면 이동 없음)
	if target.required_id != &"" and not GameState.is_inspected(target.required_id):
		if target.locked_dialogue != "":
			ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": target.locked_dialogue})
		return

	# 기본 대사 파일 이름 = interaction_id. 장면표에 맞는 장면이 있으면 그 장면이 우선한다
	var scene: Dictionary = GameState.pick_scene(_scene_entries(interaction_id))
	var dialogue_id: String = str(scene.get("id", interaction_id))
	FlowTrace.note("interact", str(interaction_id), "scene=" + dialogue_id)
	var overlay: Node = ScreenManager.push_overlay(&"dialogue_overlay", {"dialogue_id": dialogue_id})
	if overlay == null:
		return
	overlay.connect(&"finished", _on_dialogue_finished.bind(interaction_id, scene), CONNECT_ONE_SHOT)


func _on_dialogue_finished(interaction_id: StringName, scene: Dictionary) -> void:
	GameState.mark_inspected(interaction_id)   # 본 것은 기록한다 (선택의 흔적)
	if not scene.is_empty():
		GameState.mark_scene_seen(scene)
		var effects: Variant = scene.get("effects", [])
		if effects is Array and not effects.is_empty():
			GameState.apply(effects)
	if interaction_id != exit_id:
		return
	# 플래그는 떠나기 직전에 세운다. 대사 도중에 끊기면 완료로 치지 않기 위해서다
	if done_flag != &"":
		GameState.set_flag(done_flag)
	if next_screen != &"":
		ScreenManager.show_screen(next_screen)


func _scene_entries(interaction_id: StringName) -> Array:
	if not _scene_table_loaded:
		_scene_table_loaded = true
		if FileAccess.file_exists(SCENES_PATH):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCENES_PATH))
			if data is Dictionary:
				_scene_table = data
			else:
				push_error("LocationScene: 장면표 형식이 올바르지 않습니다: %s" % SCENES_PATH)
	var entry: Variant = _scene_table.get(str(interaction_id), {})
	if entry is Dictionary and entry.get("scenes") is Array:
		return entry["scenes"]
	return []
