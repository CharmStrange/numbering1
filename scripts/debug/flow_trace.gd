class_name FlowTrace
extends RefCounted

# 디버그 빌드 전용: 재생 순서 추적기. 이벤트·행동·장소 장면·엔딩·날짜 전환이 일어난 순서를 user://flow_trace.json에 남긴다.
# "대사가 순서에 맞지 않게 나온다"는 의심이 들면 이 파일을 보내면 된다. 각 항목에는 그 순간의 날짜·시간대·남은 칸·화면이 함께 적힌다.
#   kind: event:<trigger> / action / arrival / interact / dialogue / day_end / ending
#   time: 조건 "time"이 읽는 시간대 (행동 중에는 행동이 시작된 시간대)
# 릴리스 빌드에서는 아무것도 하지 않는다. 지우려면 F1 패널이 아니라 파일을 직접 지운다 (user:// 폴더).

const PATH: String = "user://flow_trace.json"
const MAX_ENTRIES: int = 1500

static var _entries: Array = []
static var _seq: int = 0
static var _loaded: bool = false


static func note(kind: String, id: String = "", detail: String = "") -> void:
	if not OS.is_debug_build():
		return
	_ensure_loaded()
	_seq += 1
	var screen_id: String = str(ScreenManager.current_screen_id)
	_entries.append({
		"seq": _seq, "kind": kind, "id": id, "detail": detail,
		"day": GameState.day, "week": GameState.week, "time": GameState.get_time_id(),
		"slots_left": GameState.slots_left, "screen": screen_id,
	})
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	_save()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Array:
			_entries = parsed
			if not _entries.is_empty():
				_seq = int((_entries[_entries.size() - 1] as Dictionary).get("seq", 0))
	# 실행마다 구분선을 하나 남긴다
	_seq += 1
	_entries.append({"seq": _seq, "kind": "session", "id": Time.get_datetime_string_from_system(), "detail": "", "day": 0, "week": 0, "time": "", "slots_left": 0, "screen": ""})


static func _save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(_entries))
