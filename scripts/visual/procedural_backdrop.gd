class_name ProceduralBackdrop
extends Node2D

# 배경 그림이 없을 때 그리는 절차적 배경: 하늘 그라데이션, 바닥, 모티프, 큰 간판 글자.
# VisualLook.resolve의 결과를 받는다. 그림 파일은 쓰지 않는다.

var _look: Dictionary = {}
var _sign: Label
var _sub: Label


## z: 장소 씬에서는 맨 뒤(-100), Control 아래에 끼울 때는 0으로 두고 자식 순서로 정한다
func setup(look: Dictionary, z: int = -100) -> void:
	_look = look
	z_index = z


func _ready() -> void:
	_sign = _make_label()
	_sub = _make_label()
	add_child(_sign)
	add_child(_sub)
	get_viewport().size_changed.connect(_on_resized)
	_on_resized()


func _make_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _on_resized() -> void:
	var size: Vector2 = get_viewport_rect().size
	var sign_data: Variant = _look.get("sign", {})
	var text: String = ""
	var sub: String = ""
	if sign_data is Dictionary:
		text = str(sign_data.get("text", ""))
		sub = str(sign_data.get("sub", ""))
	var colors: Dictionary = _look.get("colors", {})
	var tone: Color = Color.WHITE if str(_look.get("sign_tone", "ink")) == "light" else (colors.get("ink", Color(0.1, 0.12, 0.16)) as Color)
	tone.a = clampf(float(_look.get("sign_alpha", 0.18)), 0.0, 1.0)

	var top: float = size.y * 0.16
	_sign.text = text
	_sign.visible = text != ""
	_sign.add_theme_font_size_override("font_size", int(size.y * 0.2))
	_sign.add_theme_color_override("font_color", tone)
	_sign.position = Vector2(0, top)
	_sign.size = Vector2(size.x, size.y * 0.26)

	_sub.text = sub
	_sub.visible = sub != ""
	_sub.add_theme_font_size_override("font_size", int(size.y * 0.045))
	_sub.add_theme_color_override("font_color", tone)
	_sub.position = Vector2(0, top + size.y * 0.27)
	_sub.size = Vector2(size.x, size.y * 0.07)
	queue_redraw()


func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	var c: Dictionary = _look.get("colors", {})
	var top: Color = c.get("top", Color(0.2, 0.22, 0.28))
	var bottom: Color = c.get("bottom", top.lightened(0.2))
	var ground: Color = c.get("ground", bottom.darkened(0.3))
	var accent: Color = c.get("accent", Color.WHITE)
	var ground_y: float = size.y * clampf(float(_look.get("ground_y", 0.78)), 0.3, 1.0)

	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, ground_y), Vector2(0, ground_y)]),
		PackedColorArray([top, top, bottom, bottom]))
	draw_rect(Rect2(0, ground_y, size.x, size.y - ground_y), ground)
	draw_line(Vector2(0, ground_y), Vector2(size.x, ground_y), ground.darkened(0.25), 3.0)

	match str(_look.get("motif", "none")):
		"arcade":
			# 아케이드 지붕 들보와 기둥
			var beam_h: float = size.y * 0.11
			draw_rect(Rect2(0, 0, size.x, beam_h), Color(accent.darkened(0.5), 0.55))
			var x: float = size.x * 0.08
			while x < size.x:
				draw_rect(Rect2(x - 5, beam_h, 10, ground_y - beam_h), Color(accent.darkened(0.6), 0.3))
				x += size.x * 0.18
		"grid":
			# 창이나 칸막이 같은 격자
			var cols: int = 6
			var rows: int = 3
			var cell: Vector2 = Vector2(size.x / cols, ground_y / (rows + 1))
			for i in range(cols):
				for j in range(rows):
					draw_rect(Rect2(i * cell.x + 14, j * cell.y + 18, cell.x - 28, cell.y - 30), Color(1, 1, 1, 0.07))
		"water":
			# 물결선
			for k in range(7):
				var y: float = ground_y + (size.y - ground_y) * (k + 0.5) / 7.0
				var points := PackedVector2Array()
				var px: float = 0.0
				while px <= size.x:
					points.append(Vector2(px, y + sin(px * 0.03 + k) * 3.0))
					px += 16.0
				draw_polyline(points, Color(1, 1, 1, 0.14), 2.0)
		_:
			pass
