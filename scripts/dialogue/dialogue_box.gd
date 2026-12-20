class_name DialogueBox
extends Control

signal typing_finished

@export var chars_per_second: float = 20.0

@onready var face_icon: TextureRect = %FaceIcon
@onready var name_label: Label = %NameLabel
@onready var body_text: RichTextLabel = %BodyText
@onready var next_indicator: Label = %NextIndicator
@onready var speaker_box: Control = face_icon.get_parent() as Control

var _typing: bool = false
var _type_tween: Tween = null
var _blink_tween: Tween = null
var _default_name_color: Color


func _ready() -> void:
	_default_name_color = name_label.get_theme_color("font_color")
	next_indicator.visible = false


# 한 줄을 보여 준다. speaker는 Speakers.get_speaker()의 결과이며, 빈 사전이면 내레이션

## AI: 한 가지 알아둘 점은 초상 이미지가 null이면 아이콘을 숨기지만, 기존 텍스처 자체를 지우지는 않는다는 것입니다. 
## 현재 로직에서는 숨겨진 아이콘이므로 문제가 되지 않지만, 디버깅 시에는 이전 초상이 남아 있는 것처럼 보일 수 있습니다.
func show_line(speaker: Dictionary, text: String) -> void:
	_apply_speaker(speaker)

	_stop_blink()
	next_indicator.visible = false
	if _type_tween:
		_type_tween.kill()

	body_text.text = text
	body_text.visible_ratio = 0.0

	# 전체 텍스트의 재생 시간 = 
	# 전체 글의 길이 / 초당 표시할 글자 수
	#...
	# (전체 글의 길이) = (전체 텍스트의 재생 시간) * (초당 표시할 글자 수)
	var total: int = body_text.get_parsed_text().length()
	if total == 0:
		_finish_typing()
		return

	_typing = true
	_type_tween = create_tween()
	_type_tween.tween_property(body_text, "visible_ratio", 1.0, float(total) / chars_per_second)
	_type_tween.finished.connect(_finish_typing)


func is_typing() -> bool:
	return _typing


# 타이핑 중이면 전체를 즉시 표시한다
func complete_line() -> void:
	if not _typing:
		return
	if _type_tween:
		_type_tween.kill()
	_finish_typing()


func _apply_speaker(speaker: Dictionary) -> void:
	var is_narration: bool = speaker.is_empty()
	speaker_box.visible = not is_narration
	if is_narration:
		return

	name_label.text = speaker.get("name", "")

	var color: Color = speaker.get("color", Color.TRANSPARENT)
	if color.a > 0.0:
		name_label.add_theme_color_override("font_color", color)
	else:
		name_label.add_theme_color_override("font_color", _default_name_color)

	var face: Texture2D = speaker.get("portrait", null)
	face_icon.visible = face != null
	if face != null:
		face_icon.texture = face


func _finish_typing() -> void:
	_typing = false
	body_text.visible_ratio = 1.0
	next_indicator.visible = true
	_start_blink()
	typing_finished.emit()


func _start_blink() -> void:
	_stop_blink()
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(next_indicator, "modulate:a", 0.2, 0.5)
	_blink_tween.tween_property(next_indicator, "modulate:a", 1.0, 0.5)


func _stop_blink() -> void:
	if _blink_tween:
		_blink_tween.kill()
	next_indicator.modulate.a = 1.0
