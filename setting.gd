extends Control

@onready var back_button: Button = $MarginContainer/HBoxContainer/BackButton
@onready var setting1_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button1
@onready var setting2_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button2
@onready var setting3_button: Button = $MarginContainer/HBoxContainer/VBoxContainer/Button3

func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	setting1_button.pressed.connect(_on_setting1_pressed)
	setting2_button.pressed.connect(_on_setting2_pressed)
	setting3_button.pressed.connect(_on_setting3_pressed)

func _on_back_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")

	if error != OK:
		push_error("게임 씬 전환에 실패했습니다. 경로를 확인하세요.")
		
func _on_setting1_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/.tscn")

	if error != OK:
		push_error("설정 씬 전환에 실패했습니다. 경로를 확인하세요.")
		
func _on_setting2_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/.tscn")

	if error != OK:
		push_error("설정 씬 전환에 실패했습니다. 경로를 확인하세요.")
		
func _on_setting3_pressed() -> void:
	var error = get_tree().change_scene_to_file("res://scenes/.tscn")

	if error != OK:
		push_error("설정 씬 전환에 실패했습니다. 경로를 확인하세요.")
