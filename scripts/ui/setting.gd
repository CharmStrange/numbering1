extends Control

@onready var back_button: Button = $MarginContainer/HBoxContainer/BackButton
@onready var setting1_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button1
@onready var setting2_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button2
@onready var setting3_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button3

func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	# 기능이 생기기 전까지 자리표시자 버튼은 비활성
	setting1_button.disabled = true
	setting2_button.disabled = true
	setting3_button.disabled = true

func _on_back_pressed() -> void:
	ScreenManager.pop_overlay(self)

# ESC로 닫기
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
