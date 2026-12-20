class_name Speakers
extends RefCounted

# 사용: Speakers.get_speaker(id)  ->  {"name": String, "color": Color, "portrait": Texture2D}
# 내레이션(빈 문자열, null)이면 빈 사전({})을 돌려준다.

const SPEAKERS_PATH: String = "res://resources/dialogues/speakers.json"

static var _loaded: bool = false
static var _table: Dictionary = {}   # key(String) -> 화자 사전


static func get_speaker(id: Variant) -> Dictionary:
	_ensure_loaded()
	var key: String = _key(id)
	if key == "":
		return {}   # 내레이션

	if _table.has(key):
		return _table[key]

	# 숫자 id인데 표에 없으면 오타 가능성이 높다
	if id is int or id is float:
		push_warning("Speakers: 표에 없는 화자 id: %s" % key)
	# 표에 없는 문자열은 적힌 글자를 그대로 이름으로 쓴다 (임시 대사용)
	return {"name": key, "color": Color.TRANSPARENT, "portrait": null}


# 숫자(0, 0.0)와 문자열("0", "hero")을 모두 같은 형태의 키로 맞춘다.
# JSON의 숫자는 소수(float)로 읽히므로 이 변환이 필요하다.
static func _key(id: Variant) -> String:
	if id == null:
		return ""
	if id is int or id is float:
		return str(int(id))
	return str(id).strip_edges()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true

	if not FileAccess.file_exists(SPEAKERS_PATH):
		push_error("Speakers: 화자 표가 없습니다: %s" % SPEAKERS_PATH)
		return

	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(SPEAKERS_PATH))
	if err != OK:
		push_error("Speakers: JSON 오류 (%d번째 줄): %s" % [json.get_error_line(), json.get_error_message()])
		return
	if not (json.data is Array):
		push_error("Speakers: 화자 표는 배열 형식이어야 합니다.")
		return

	for entry in json.data:
		if not (entry is Dictionary):
			continue
		var key: String = _key(entry.get("id", null))
		if key == "":
			push_warning("Speakers: id가 없는 항목은 무시합니다.")
			continue
		_table[key] = {
			"name": str(entry.get("name", key)),
			"color": _parse_color(str(entry.get("color", ""))),
			"portrait": _load_portrait(str(entry.get("portrait", ""))),
		}


# color에는 "blue" 같은 색 이름이나 "#4060ff" 같은 16진수를 쓸 수 있고, 비워 두면 대화창의 기본 이름색이 쓰입니다.
static func _parse_color(text: String) -> Color:
	var t: String = text.strip_edges()
	if t == "":
		return Color.TRANSPARENT
	var c: Color = Color.from_string(t, Color.TRANSPARENT)
	if c.a == 0.0:
		push_warning("Speakers: 해석할 수 없는 색상입니다: %s" % t)
	return c


static func _load_portrait(path: String) -> Texture2D:
	if path == "":
		return null
	if not ResourceLoader.exists(path):
		push_warning("Speakers: 초상 파일이 없습니다: %s" % path)
		return null
	return load(path) as Texture2D
