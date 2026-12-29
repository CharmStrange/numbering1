class_name DebugCoverage
extends RefCounted

# 디버그 빌드 전용: 재생된 대사 id를 user://debug_coverage.json에 누적한다 (실행을 거듭해도 이어진다).
# 장면·flavor·이벤트·기본 대사를 가리지 않고 DialogueOverlay가 열릴 때마다 기록되므로 "한 번도 안 나온 대사"를 찾을 수 있다.
# 새 게임을 시작해도 기록은 지워지지 않는다. 지우려면 F1 패널의 [기록 지우기].

const PATH: String = "user://debug_coverage.json"
const DIALOGUE_DIR: String = "res://resources/dialogues/"

static var _data: Dictionary = {}   # 대사 id -> {"count", "first_day", "last_day"}
static var _loaded: bool = false


static func record(id: String) -> void:
	if id == "" or not OS.is_debug_build():
		return
	FlowTrace.note("dialogue", id)
	_ensure_loaded()
	var entry: Dictionary = _data.get(id, {"count": 0, "first_day": GameState.day})
	entry["count"] = int(entry.get("count", 0)) + 1
	entry["last_day"] = GameState.day
	_data[id] = entry
	_save()


static func played_count(id: String) -> int:
	_ensure_loaded()
	return int((_data.get(id, {}) as Dictionary).get("count", 0))


# 변형 파일(이름.cold.json 등)은 기본 파일에 포함해 센다. speakers.json은 제외
static func all_dialogue_ids() -> Array[String]:
	var ids: Array[String] = []
	for file_name in DirAccess.get_files_at(DIALOGUE_DIR):
		if not file_name.ends_with(".json") or file_name == "speakers.json":
			continue
		var stem: String = file_name.trim_suffix(".json")
		if "." in stem:
			continue
		ids.append(stem)
	ids.sort()
	return ids


static func unplayed() -> Array[String]:
	_ensure_loaded()
	var result: Array[String] = []
	for id in all_dialogue_ids():
		if not _data.has(id):
			result.append(id)
	return result


static func clear() -> void:
	_data.clear()
	_loaded = true
	_save()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed


static func _save() -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("DebugCoverage: 기록 파일을 열 수 없습니다: %s" % PATH)
		return
	file.store_string(JSON.stringify(_data))
