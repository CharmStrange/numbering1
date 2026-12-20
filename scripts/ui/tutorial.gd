class_name TutorialOverlay
extends Control

signal finished

const PADDING: float = 10.0
const BOX_SIZE: Vector2 = Vector2(540, 150)

@onready var dim_top: ColorRect = $DimTop
@onready var dim_bottom: ColorRect = $DimBottom
@onready var dim_left: ColorRect = $DimLeft
@onready var dim_right: ColorRect = $DimRight
@onready var hole_blocker: Control = $HoleBlocker
@onready var frame: Panel = $Frame
@onready var box: PanelContainer = $Box
@onready var text_label: Label = %TextLabel
@onready var next_button: Button = %NextButton

var _steps: Array = []
var _targets: Dictionary = {}   # 키 -> Callable (화면 영역 Rect2를 돌려준다)
var _index: int = -1


func _ready() -> void:
	next_button.pressed.connect(_show_next_step)
	visible = false


# steps: 단계 사전의 배열, targets: 키 -> Callable
func begin(steps: Array, targets: Dictionary) -> void:
	_steps = steps
	_targets = targets
	_index = -1
	visible = true
	_show_next_step()


# 허브가 행동을 끝낼 때마다 호출한다
func notify_action(action_id: String) -> void:
	if _index < 0 or _index >= _steps.size():
		return
	var step: Dictionary = _steps[_index]
	if str(step.get("advance", "next")) == "action:" + action_id:
		# 행동 결과가 화면에 반영된 뒤에 다음 단계로 간다
		_show_next_step.call_deferred()


func _show_next_step() -> void:
	_index += 1
	if _index >= _steps.size():
		visible = false
		finished.emit()
		return

	var step: Dictionary = _steps[_index]
	text_label.text = str(step.get("text", ""))

	var advance: String = str(step.get("advance", "next"))
	next_button.visible = advance == "next"

	var rect: Rect2 = _get_target_rect(str(step.get("target", "")))
	_apply_highlight(rect, advance == "next")
	_place_box(rect)


func _get_target_rect(key: String) -> Rect2:
	if key == "" or not _targets.has(key):
		return Rect2()
	var getter: Callable = _targets[key]
	var rect: Rect2 = getter.call()
	var screen_rect := Rect2(Vector2.ZERO, get_viewport_rect().size)
	return rect.grow(PADDING).intersection(screen_rect)


# 대상 영역만 비우고 나머지를 어둡게 덮는다
func _apply_highlight(rect: Rect2, block_hole: bool) -> void:
	var screen: Vector2 = get_viewport_rect().size

	if rect.size == Vector2.ZERO:
		_set_rect(dim_top, Rect2(Vector2.ZERO, screen))
		_set_rect(dim_bottom, Rect2())
		_set_rect(dim_left, Rect2())
		_set_rect(dim_right, Rect2())
		hole_blocker.visible = false
		frame.visible = false
		return

	_set_rect(dim_top, Rect2(0.0, 0.0, screen.x, rect.position.y))
	_set_rect(dim_bottom, Rect2(0.0, rect.end.y, screen.x, screen.y - rect.end.y))
	_set_rect(dim_left, Rect2(0.0, rect.position.y, rect.position.x, rect.size.y))
	_set_rect(dim_right, Rect2(rect.end.x, rect.position.y, screen.x - rect.end.x, rect.size.y))

	# "다음" 단계에서는 강조 영역도 막아 실수로 행동하지 않게 한다
	_set_rect(hole_blocker, rect)
	hole_blocker.visible = block_hole

	_set_rect(frame, rect)
	frame.visible = true


func _set_rect(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size


# 설명 상자를 대상 아래(공간이 없으면 위)에 놓는다
func _place_box(rect: Rect2) -> void:
	var screen: Vector2 = get_viewport_rect().size
	var x: float = (screen.x - BOX_SIZE.x) * 0.5
	var y: float = screen.y - BOX_SIZE.y - 40.0

	if rect.size != Vector2.ZERO:
		x = clampf(rect.get_center().x - BOX_SIZE.x * 0.5, 24.0, screen.x - BOX_SIZE.x - 24.0)
		if rect.end.y + 20.0 + BOX_SIZE.y <= screen.y - 24.0:
			y = rect.end.y + 20.0
		else:
			y = maxf(rect.position.y - 20.0 - BOX_SIZE.y, 24.0)

	box.size = BOX_SIZE
	box.position = Vector2(x, y)
