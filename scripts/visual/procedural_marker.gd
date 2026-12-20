class_name ProceduralMarker
extends Node2D

# 상호작용 대상 위에 그리는 표시: 반투명 원과 테두리, 위쪽에 짧은 간판 글자. 그림 파일을 쓰지 않는다.

var _color: Color = Color.WHITE
var _radius: float = 15.0
var _glyph: String = ""
var _ink: Color = Color.WHITE


func setup(color: Color, radius: float, glyph: String, ink: Color) -> void:
	_color = color
	_radius = radius
	_glyph = glyph
	_ink = ink


func _ready() -> void:
	if _glyph == "":
		return
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = _glyph
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", _ink)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 4)
	label.position = Vector2(-60, -_radius - 28)
	label.size = Vector2(120, 22)
	add_child(label)


func _draw() -> void:
	draw_circle(Vector2.ZERO, _radius, Color(_color, 0.25))
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 40, _color, 2.5, true)
	draw_circle(Vector2.ZERO, 2.5, _color)
