class_name DialogueRunner
extends RefCounted

# 대사 파일을 읽어 한 줄씩 꺼내 주는 순수 로직. 화면, 입력, UI를 전혀 모른다.
# 지원 형식 1: 줄의 배열        [ {...}, {...} ]
# 지원 형식 2: 머리 + 줄 목록   {"header": {...}, "lines": [ {...}, {...} ]}
# 줄에 "if": [조건]이 있으면 파일을 읽는 시점에 GameState로 판정한다 (GameState.check와 같은 조건 형식)

# 형식 2의 header (배경 같은 장면 전체 설정). 형식 1이면 빈 사전
var header: Dictionary = {}

var _lines: Array = []
var _index: int = -1
var _finished: bool = false


# 계절·기후 변형: 'name.json'을 열 때 'name.<계절>.json', 'name.<기후 태그>.json'이 있으면 그것을 대신 읽는다.
# (예: street_veg_1.json = 기본, street_veg_1.cold.json = 추운 달, street_veg_1.summer.json = 여름)
# 계절 이름이 태그보다 우선한다. 변형 파일이 없으면 기본 파일을 읽는다.
static func resolve_variant(path: String) -> String:
	if not path.ends_with(".json"):
		return path
	var base: String = path.trim_suffix(".json")
	for key in GameCalendar.variant_keys(GameState.day):
		var candidate: String = "%s.%s.json" % [base, key]
		if FileAccess.file_exists(candidate):
			return candidate
	return path


# 성공하면 true. 실패하면 오류를 한 번 출력하고 false
func load_file(path: String) -> bool:
	rewind()
	header = {}
	_lines = []
	path = resolve_variant(path)

	if not FileAccess.file_exists(path):
		push_error("DialogueRunner: 대사 파일이 없습니다: %s" % path)
		return false

	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		push_error("DialogueRunner: JSON 오류 (%s, %d번째 줄): %s" % [path, json.get_error_line(), json.get_error_message()])
		return false

	var data: Variant = json.data
	var raw_lines: Array = []
	if data is Array:
		raw_lines = data
	elif data is Dictionary:
		var h: Variant = data.get("header", {})
		if h is Dictionary:
			header = h
		var l: Variant = data.get("lines", [])
		if l is Array:
			raw_lines = l
	else:
		push_error("DialogueRunner: 배열 또는 {header, lines} 형식이어야 합니다: %s" % path)
		return false

	for entry in raw_lines:
		if not (entry is Dictionary):
			push_warning("DialogueRunner: 사전이 아닌 줄은 무시합니다: %s" % path)
			continue
		# 줄마다 "if": [조건]을 달 수 있다. 대사를 여는 시점의 GameState로 판정해, 맞지 않는 줄은 건너뛴다.
		# (예: 아직 만나지 않은 인물은 이름 대신 '관리인'처럼 부르는 줄을 따로 둔다)
		var condition: Variant = entry.get("if", [])
		if condition is Array and not (condition as Array).is_empty() and not GameState.check(condition):
			continue
		_lines.append(entry)

	if _lines.is_empty():
		push_warning("DialogueRunner: 줄이 하나도 없습니다: %s" % path)
		return false
	return true


# 다음 줄을 꺼낸다. 마지막 줄 다음에 부르면 빈 사전을 돌려주고 끝난 상태가 된다
func advance() -> Dictionary:
	if _finished:
		return {}
	_index += 1
	if _index >= _lines.size():
		_finished = true
		return {}
	return _lines[_index]


func is_finished() -> bool:
	return _finished


func rewind() -> void:
	_index = -1
	_finished = false


func line_count() -> int:
	return _lines.size()
