class_name VisualLook
extends RefCounted

# 장소나 장면이 열릴 때만 쓰는 시각 규칙 (팔레트, 간판 글자, 시간·계절 색조).
# 데이터는 visuals.json 한 파일. 전체 화면이나 허브에는 적용하지 않는다 (호출하는 쪽이 장소 씬, 화면 모드 대사뿐이다).
#
# profiles: 프로필 id -> 규칙. 장소 씬은 화면 id(investigation 등)를, 대사는 header의 "look"을 id로 쓴다
# layers:   모든 프로필에 공통으로 얹는 층. 조건(if)이 맞는 층만 위에서부터 차례로 적용한다
#           층 하나 = {"if": [조건], "tint": "#rrggbb", "strength": 0~1, "set": {프로필 값 덮어쓰기}}
#           프로필 안에도 같은 형식의 "layers"를 둘 수 있다 (그 장소에만 적용)
# 조건은 GameState.check와 같은 형식이라 time, season, month, climate 등을 그대로 쓸 수 있다

const DATA_PATH: String = "res://resources/visuals/visuals.json"

static var _data: Dictionary = {}
static var _loaded: bool = false


static func has_profile(id: String) -> bool:
	_ensure_loaded()
	var profiles: Variant = _data.get("profiles", {})
	return profiles is Dictionary and (profiles as Dictionary).has(id)


## 프로필을 지금 상태에 맞게 풀어서 돌려준다. 없으면 빈 사전.
## 결과: 프로필의 모든 값 + "colors"(색 사전, 색조 적용 후) + "modulate"(그림에 곱할 색)
static func resolve(id: String) -> Dictionary:
	if not has_profile(id):
		return {}
	var look: Dictionary = ((_data["profiles"] as Dictionary)[id] as Dictionary).duplicate(true)

	var colors: Dictionary = {}
	var palette: Variant = look.get("palette", {})
	if palette is Dictionary:
		for key in palette:
			colors[str(key)] = Color.from_string(str(palette[key]), Color.GRAY)

	var layers: Array = []
	var shared: Variant = _data.get("layers", [])
	if shared is Array:
		layers.append_array(shared)
	var own: Variant = look.get("layers", [])
	if own is Array:
		layers.append_array(own)

	var modulate_color: Color = Color.WHITE
	for raw in layers:
		if not (raw is Dictionary):
			continue
		var layer: Dictionary = raw
		if not GameState.check(layer.get("if", [])):
			continue
		if layer.has("tint"):
			var tint: Color = Color.from_string(str(layer["tint"]), Color.WHITE)
			var strength: float = clampf(float(layer.get("strength", 0.3)), 0.0, 1.0)
			# 배경색 3개만 물들인다. 강조색과 글자색은 그대로 둔다
			for key in ["top", "bottom", "ground"]:
				if colors.has(key):
					colors[key] = (colors[key] as Color).lerp(tint, strength)
			modulate_color = modulate_color.lerp(tint, strength)
		var overrides: Variant = layer.get("set", {})
		if overrides is Dictionary:
			for key in overrides:
				look[key] = overrides[key]

	look["colors"] = colors
	look["modulate"] = modulate_color
	return look


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(DATA_PATH):
		return   # 파일이 없으면 시각 규칙을 쓰지 않는다 (기존 화면 그대로)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if data is Dictionary:
		_data = data
	else:
		push_error("VisualLook: 형식이 올바르지 않습니다: %s" % DATA_PATH)
