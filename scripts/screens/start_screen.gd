extends Control

@onready var message_label: Label = $MarginContainer/VBoxContainer/Label
@onready var new_game_button: Button = $MarginContainer/VBoxContainer/Button1
@onready var load_game_button: Button = $MarginContainer/VBoxContainer/Button2
@onready var setting_button: Button = $MarginContainer/VBoxContainer/Button3

func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	load_game_button.pressed.connect(_on_load_game_pressed)
	setting_button.pressed.connect(_on_setting_pressed)
	load_game_button.disabled = not SaveManager.has_save()

func _on_new_game_pressed() -> void:
	# 이전 플레이 상태가 남지 않도록 초기화
	ScreenManager.show_screen(&"opening", {}, false, GameState.reset)

func _on_load_game_pressed() -> void:
	# 성공하면 SaveManager가 저장된 화면으로 전환한다
	var error: String = SaveManager.load_game()
	if error != "":
		message_label.text = error

func _on_setting_pressed() -> void:
	ScreenManager.push_overlay(&"setting")
