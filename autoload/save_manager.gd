extends Node
# Autoload "SaveManager". 저장 파일 입출력만 담당한다.
# 저장 범위: GameState + 현재 화면 id/params. 화면 내부 진행(대사 위치, 플레이어 좌표 등)은 저장하지 않는다.
#
# 슬롯: 0 = 자동 저장 (하루가 끝날 때 허브가 autosave()를 부른다), 1..SLOT_COUNT = 수동 저장.
# 기존 호출은 그대로 동작한다: save_game()은 1번 슬롯, load_game()은 가장 최근 저장, has_save()는 하나라도 있으면 true.
# 파일: user://save_auto.json, user://save_1.json ... (+ .bak = 덮어쓰기 직전의 이전 저장. 본 파일이 손상되면 .bak를 읽는다)
# 이전 버전의 user://debug_save.json은 1번 슬롯이 비어 있으면 처음 한 번 1번 슬롯으로 가져온다.

const SLOT_COUNT: int = 3
const AUTO_SLOT: int = 0
const LEGACY_PATH: String = "user://debug_save.json"
const NO_SAVE_SCREENS: Array[StringName] = [&"", &"startscreen", &"dialogue_scene"]

# 저장 버전 이관표: {옛 버전(int): Callable(state: Dictionary) -> Dictionary}
# 호출 결과는 "version"이 1 이상 오른 state여야 한다. GameState.SAVE_VERSION을 올릴 때 여기에 옛 버전의 변환을 등록한다.
# 예) SAVE_VERSION을 6으로 올렸다면:  _migrations[5] = _migrate_5_to_6
#     func _migrate_5_to_6(state: Dictionary) -> Dictionary:
#         state["new_field"] = 0
#         state["version"] = 6
#         return state
var _migrations: Dictionary = {}

var _legacy_checked: bool = false


# ---------- 조회 ----------

## slot < 0이면 어느 슬롯이든 하나라도 있는지
func has_save(slot: int = -1) -> bool:
	if slot >= 0:
		return _read_slot(slot) != null
	return latest_slot() != -1


## 가장 최근에 저장한 슬롯 번호. 없으면 -1
func latest_slot() -> int:
	var best: int = -1
	var best_time: int = -1
	for slot in range(AUTO_SLOT, SLOT_COUNT + 1):
		var data: Variant = _read_slot(slot)
		if data == null:
			continue
		var stamp: int = _unix_of(slot, data)
		if stamp > best_time:
			best_time = stamp
			best = slot
	return best


## 슬롯 목록 화면용 요약: {"slot", "label", "exists", "saved_at", "day", "week", "screen", "version", "loadable"}
func slot_info(slot: int) -> Dictionary:
	var info: Dictionary = {"slot": slot, "label": slot_label(slot), "exists": false}
	var data: Variant = _read_slot(slot)
	if data == null:
		return info
	var state: Dictionary = data["state"]
	var day: int = int(state.get("day", 1))
	info["exists"] = true
	info["saved_at"] = str(data.get("saved_at", ""))
	info["day"] = day
	info["week"] = (day - 1) / GameState.DAYS_PER_WEEK + 1
	info["screen"] = str(data.get("screen", ""))
	info["version"] = int(state.get("version", 0))
	info["loadable"] = int(state.get("version", 0)) == GameState.SAVE_VERSION or _migrations.has(int(state.get("version", 0)))
	return info


func slot_label(slot: int) -> String:
	return "자동 저장" if slot == AUTO_SLOT else "슬롯 %d" % slot


func delete_slot(slot: int) -> void:
	for path in [_path(slot), _path(slot) + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


# ---------- 저장 ----------

## 지금 저장할 수 없는 이유. 저장 가능하면 ""
func save_blocker() -> String:
	if ScreenManager.is_transitioning():
		return "화면 전환 중입니다"
	if ScreenManager.current_screen_id in NO_SAVE_SCREENS:
		return "이 화면에서는 저장할 수 없습니다"
	# 대화 중간에 저장하면 불러온 뒤 같은 효과가 두 번 적용될 수 있다
	if ScreenManager.has_overlay(&"dialogue_overlay"):
		return "대화 중에는 저장할 수 없습니다"
	# 튜토리얼 진행 상태는 저장하지 않아서, 중간에 불러오면 처음부터 다시 시작된다
	if ScreenManager.current_screen_id == &"hub" and not bool(GameState.get_flag(&"hub_tutorial_done", false)):
		return "튜토리얼 중에는 저장할 수 없습니다"
	return ""


## 수동 저장. 성공하면 "", 실패하면 이유
func save_game(slot: int = 1) -> String:
	if slot < 1 or slot > SLOT_COUNT:
		return "잘못된 슬롯입니다: %d" % slot
	return _write(slot)


## 자동 저장 (허브가 하루를 넘길 때 부른다). 저장할 수 없는 상황이면 조용히 이유만 돌려준다
func autosave() -> String:
	return _write(AUTO_SLOT)


func _write(slot: int) -> String:
	var reason: String = save_blocker()
	if reason != "":
		return reason
	_import_legacy()
	var data: Dictionary = {
		"saved_at": Time.get_datetime_string_from_system(),   # 사람이 파일을 열어 볼 때 참고용
		"unix": int(Time.get_unix_time_from_system()),        # 가장 최근 저장을 가릴 때 쓴다
		"screen": str(ScreenManager.current_screen_id),
		"params": ScreenManager.current_params,   # JSON으로 표현 가능한 값만 넣을 것
		"state": GameState.to_dict(),
	}
	var path: String = _path(slot)
	# 임시 파일에 먼저 쓰고 바꿔치기한다. 쓰는 도중 꺼져도 기존 저장은 남는다
	var temp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return "파일 열기 실패: %s" % error_string(FileAccess.get_open_error())
	file.store_string(JSON.stringify(data, "\t"))
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path)
		return "파일 쓰기 실패: %s" % error_string(write_error)
	# 덮어쓰기 직전의 저장을 .bak로 남긴다 (새 파일이 나중에 손상되어도 한 단계 전으로 돌아갈 수 있다)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var dir: DirAccess = DirAccess.open(path.get_base_dir())
	if dir == null or dir.rename(temp_path.get_file(), path.get_file()) != OK:
		return "저장 파일을 교체하지 못했습니다"
	return ""


# ---------- 불러오기 ----------

## slot < 0이면 가장 최근 저장. 파일을 모두 검사한 뒤 전환을 시작한다. 시작했으면 "", 아니면 이유
func load_game(slot: int = -1) -> String:
	if ScreenManager.is_transitioning():
		return "화면 전환 중입니다"
	var target: int = slot if slot >= 0 else latest_slot()
	if target < 0:
		return "저장 파일이 없습니다"
	var data: Variant = _read_slot(target)
	if data == null:
		return "저장 파일이 없거나 손상되었습니다"
	var migrated: Dictionary = _migrate((data["state"] as Dictionary).duplicate(true))
	if not bool(migrated["ok"]):
		return str(migrated["error"])
	var state: Dictionary = migrated["state"]
	var screen := StringName(str(data.get("screen", "")))
	if not ScreenManager.SCREENS.has(screen):
		return "알 수 없는 화면입니다: %s" % screen
	# show_screen은 씬 파일이 없으면 조용히 중단하므로, 시작하기 전에 미리 확인한다
	if not ResourceLoader.exists(str(ScreenManager.SCREENS[screen])):
		return "화면 파일이 없습니다: %s" % screen
	# 상태는 옛 화면이 사라진 뒤에 교체한다 (옛 화면이 시그널에 반응하지 않도록)
	ScreenManager.show_screen(screen, data.get("params", {}), false, GameState.from_dict.bind(state))
	return ""


# 옛 버전 state를 현재 버전까지 올린다. {"ok", "state"} 또는 {"ok": false, "error"}
func _migrate(state: Dictionary) -> Dictionary:
	var version: int = int(state.get("version", 0))
	while version != GameState.SAVE_VERSION:
		if version > GameState.SAVE_VERSION:
			return {"ok": false, "error": "더 새로운 버전의 저장 파일입니다 (v%d)" % version}
		if not _migrations.has(version):
			return {"ok": false, "error": "지원하지 않는 저장 버전입니다 (v%d)" % version}
		state = (_migrations[version] as Callable).call(state)
		var next_version: int = int(state.get("version", version))
		if next_version <= version:
			return {"ok": false, "error": "저장 버전 이관에 실패했습니다 (v%d)" % version}
		version = next_version
	return {"ok": true, "state": state}


# ---------- 파일 도우미 ----------

func _path(slot: int) -> String:
	return "user://save_auto.json" if slot == AUTO_SLOT else "user://save_%d.json" % slot


# 형식이 맞는 저장이면 사전, 없거나 손상이면 null. 본 파일이 손상되었으면 .bak를 읽는다
func _read_slot(slot: int) -> Variant:
	_import_legacy()
	var data: Variant = _read_file(_path(slot))
	if data == null:
		data = _read_file(_path(slot) + ".bak")
	return data


func _read_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.get("state") is Dictionary and parsed.get("params", {}) is Dictionary:
		return parsed
	return null


func _unix_of(slot: int, data: Dictionary) -> int:
	if data.has("unix"):
		return int(data["unix"])
	var path: String = _path(slot)
	return int(FileAccess.get_modified_time(path)) if FileAccess.file_exists(path) else 0


# 이전 버전의 debug_save.json을 1번 슬롯으로 한 번 가져온다
func _import_legacy() -> void:
	if _legacy_checked:
		return
	_legacy_checked = true
	if FileAccess.file_exists(LEGACY_PATH) and not FileAccess.file_exists(_path(1)) and not FileAccess.file_exists(_path(1) + ".bak"):
		DirAccess.copy_absolute(LEGACY_PATH, _path(1))
