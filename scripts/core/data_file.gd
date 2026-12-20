class_name DataFile
extends RefCounted

## JSON 데이터 파일을 읽는 공용 도우미.
## 정적 함수만 있으므로 노드로 만들거나 Autoload로 등록할 필요가 없다.
## 사용 예:  var table: Dictionary = DataFile.load_dictionary("res://resources/x.json")
##
## 읽기에 실패하면 오류를 한 번 출력하고 빈 값을 돌려준다.
## 오류 메시지에 파일 경로와 JSON 문법 오류의 줄 번호가 함께 나온다.


## JSON을 읽어 해석한 결과를 그대로 돌려준다. 실패하면 null
static func load_json(path: String) -> Variant:
	# 파일이 없으면 경로 오타일 가능성이 가장 높다
	if not FileAccess.file_exists(path):
		push_error("DataFile: 파일이 없습니다: %s" % path)
		return null

	# parse()를 직접 써야 문법 오류의 줄 번호를 알 수 있다
	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		push_error("DataFile: JSON 오류 (%s, %d번째 줄): %s" % [path, json.get_error_line(), json.get_error_message()])
		return null

	return json.data


## 최상위가 배열인 파일을 읽는다. 형식이 다르면 빈 배열
static func load_array(path: String) -> Array:
	var data: Variant = load_json(path)
	if data is Array:
		return data
	if data != null:
		push_error("DataFile: 배열 형식이어야 합니다: %s" % path)
	return []


## 최상위가 사전인 파일을 읽는다. 형식이 다르면 빈 사전
static func load_dictionary(path: String) -> Dictionary:
	var data: Variant = load_json(path)
	if data is Dictionary:
		return data
	if data != null:
		push_error("DataFile: 사전 형식이어야 합니다: %s" % path)
	return {}
