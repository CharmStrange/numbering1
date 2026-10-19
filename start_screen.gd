extends Control

@onready var new_game_button: Button = $MarginContainer/VBoxContainer/Button1
@onready var load_game_button: Button = $MarginContainer/VBoxContainer/Button2
@onready var setting_button: Button = $MarginContainer/VBoxContainer/Button3

func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	setting_button.pressed.connect(_on_setting_pressed)

func _on_new_game_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/World1.tscn")

	if error != OK:
		push_error("게임 씬 전환에 실패했습니다. 경로를 확인하세요.")
		
func _on_setting_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/setting.tscn")

	if error != OK:
		push_error("설정 씬 전환에 실패했습니다. 경로를 확인하세요.")
