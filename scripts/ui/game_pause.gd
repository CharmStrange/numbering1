extends Control

@onready var back_button: Button = $MarginContainer/HBoxContainer/BackButton
@onready var save_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button1
@onready var load_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button2
@onready var skip_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button3
@onready var status_label: Label = $MarginContainer/HBoxContainer/VBoxContainer/StatusLabel

var _mouse_mode_before: Input.MouseMode


func _ready() -> void:
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	back_button.pressed.connect(_on_back_pressed)
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	# 저장/불러오기/스킵은 디버그 빌드에서만 보인다
	for button: Button in [save_button, load_button, skip_button]:
		button.visible = OS.is_debug_build()
	_refresh()


func _refresh() -> void:
	var blocker: String = SaveManager.save_blocker()
	save_button.disabled = blocker != ""
	load_button.disabled = not SaveManager.has_save()
	skip_button.disabled = ScreenManager.current_screen_id == &"hub"
	status_label.text = blocker


# ESC로 닫기. 전환 중(버튼 잠금)에는 무시
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not back_button.disabled:
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_back_pressed() -> void:
	Input.mouse_mode = _mouse_mode_before
	ScreenManager.pop_overlay(self)


func _on_save_pressed() -> void:
	var error: String = SaveManager.save_game()
	_refresh()
	status_label.text = "저장했습니다" if error == "" else error


func _on_load_pressed() -> void:
	_set_locked(true)
	var error: String = SaveManager.load_game()
	if error != "":
		_set_locked(false)
		_refresh()
		status_label.text = error


# 전환 도중 이 오버레이는 해제된다. show_screen 뒤에 await나 후속 코드를 두지 말 것
func _on_skip_pressed() -> void:
	_set_locked(true)
	ScreenManager.show_screen(&"hub", {}, false, GameState.apply_skip_preset)


# 전환 중 중복 입력(키보드 포함) 방지
func _set_locked(locked: bool) -> void:
	for button: Button in [back_button, save_button, load_button, skip_button]:
		button.disabled = locked
