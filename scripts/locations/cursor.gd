extends Area2D

@export var interaction_action: StringName = &"interact"

@onready var sprite: Sprite2D = $Sprite2D

# 현재 커서와 겹치는 상호작용 대상
var hovered_target: interactables = null
var _open_overlays: int = 0
var _system_mouse: bool = false

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	ScreenManager.overlay_opened.connect(_on_overlay_opened)
	ScreenManager.overlay_closed.connect(_on_overlay_closed)
	_apply_cursor_mode(true)

func _process(_delta: float) -> void:
	global_position = get_global_mouse_position()
	_apply_cursor_mode()

# 폴링 대신 이벤트로 받는다. UI나 대화 오버레이가 소비한 입력은 여기까지 오지 않는다
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(interaction_action):
		_interact_with_hovered_target()

func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# 오버레이가 열려 있거나 포인터가 UI(메뉴, 버튼) 위에 있으면 시스템 마우스를 쓴다
func _apply_cursor_mode(force: bool = false) -> void:
	var use_system: bool = _open_overlays > 0 or get_viewport().gui_get_hovered_control() != null
	if use_system == _system_mouse and not force:
		return
	_system_mouse = use_system
	sprite.visible = not use_system
	if use_system:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

func _on_overlay_opened(_id: StringName) -> void:
	_open_overlays += 1
	_apply_cursor_mode()

func _on_overlay_closed(_id: StringName) -> void:
	_open_overlays = maxi(_open_overlays - 1, 0)
	_apply_cursor_mode()

func _on_area_entered(area: Area2D) -> void:
	if area is interactables:
		hovered_target = area as interactables

func _on_area_exited(area: Area2D) -> void:
	if area == hovered_target:
		hovered_target = null

func _interact_with_hovered_target() -> void:
	if not is_instance_valid(hovered_target):
		hovered_target = null
		return

	hovered_target.interact()
