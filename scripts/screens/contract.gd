extends Control

const CONTRACT_PATH: String = "res://resources/dialogues/contract.json"   # 실제 폴더에 맞게 수정
const NEXT_SCREEN: StringName = &"hub"

@onready var title_label: Label = %TitleLabel
@onready var clauses_text: RichTextLabel = %ClausesText
@onready var sign_button: Button = %SignButton

var _effects: Array = []
var _signed: bool = false


func _ready() -> void:
	sign_button.pressed.connect(_on_sign_pressed)
	_load_contract()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		ScreenManager.push_overlay(&"game_pause")


func _load_contract() -> void:
	if not FileAccess.file_exists(CONTRACT_PATH):
		push_error("Contract: 계약서 파일이 없습니다: %s" % CONTRACT_PATH)
		return

	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(CONTRACT_PATH)) != OK:
		push_error("Contract: JSON 오류 (%d번째 줄): %s" % [json.get_error_line(), json.get_error_message()])
		return
	if not (json.data is Dictionary):
		push_error("Contract: 계약서는 사전 형식이어야 합니다.")
		return

	var data: Dictionary = json.data
	title_label.text = str(data.get("title", "계약서"))

	var lines: PackedStringArray = []
	var number: int = 1
	for clause in data.get("clauses", []):
		lines.append("제 %d 항  %s" % [number, str(clause)])
		number += 1
	clauses_text.text = "\n\n".join(lines)

	var effects: Variant = data.get("effects", [])
	if effects is Array:
		_effects = effects


func _on_sign_pressed() -> void:
	if _signed:
		return
	_signed = true
	sign_button.disabled = true
	GameState.apply(_effects)   # 보증금 차감과 진행 플래그
	ScreenManager.show_screen(NEXT_SCREEN)
