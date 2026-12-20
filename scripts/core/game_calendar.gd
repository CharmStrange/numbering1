class_name GameCalendar
extends RefCounted

# 게임의 일수(1부터)를 실제 날짜로 바꾸고 평일, 주말, 공휴일을 판정한다.
# 시작일과 공휴일은 calendar.json에서 읽는다. 시작일은 월요일로 둘 것 (7일 단위 주차가 월~일이 된다)

const DATA_PATH: String = "res://resources/calendar/calendar.json"
const DEFAULT_START: String = "2026-11-16"
const WEEKDAY_NAMES: Array[String] = ["일", "월", "화", "수", "목", "금", "토"]
const SECONDS_PER_DAY: int = 86400

static var _loaded: bool = false
static var _start_unix: int = 0
static var _holidays: Dictionary = {}   # "YYYY-MM-DD" -> 공휴일 이름

# 계절과 기후 태그. 값은 calendar.json의 "seasons", "month_tags"가 덮어쓴다 (없으면 아래 기본값)
# 계절: 이름 -> 월 목록.  기후 태그: "월" -> 태그 목록 (cold, cool, mild, warm, hot, rainy, humid, snow 등 자유)
const DEFAULT_SEASONS: Dictionary = {"spring": [3, 4, 5], "summer": [6, 7, 8], "autumn": [9, 10, 11], "winter": [12, 1, 2]}
const DEFAULT_MONTH_TAGS: Dictionary = {
	"1": ["cold", "snow"], "2": ["cold", "snow"], "3": ["cool"], "4": ["mild"], "5": ["mild"], "6": ["warm", "rainy"],
	"7": ["hot", "humid"], "8": ["hot", "humid"], "9": ["warm"], "10": ["mild"], "11": ["cold"], "12": ["cold"],
}
static var _seasons: Dictionary = DEFAULT_SEASONS.duplicate(true)
static var _month_tags: Dictionary = DEFAULT_MONTH_TAGS.duplicate(true)


## {"year", "month", "day", "weekday"(0=일), "weekday_name", "holiday"(없으면 ""), "is_weekend", "is_day_off", "season", "tags"}
static func get_date(game_day: int) -> Dictionary:
	_ensure_loaded()
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(_start_unix + (game_day - 1) * SECONDS_PER_DAY)
	var key: String = "%04d-%02d-%02d" % [date["year"], date["month"], date["day"]]
	var weekday: int = date["weekday"]
	var holiday: String = str(_holidays.get(key, ""))
	var is_weekend: bool = weekday == 0 or weekday == 6
	return {
		"year": date["year"], "month": date["month"], "day": date["day"],
		"weekday": weekday, "weekday_name": WEEKDAY_NAMES[weekday],
		"holiday": holiday, "is_weekend": is_weekend,
		"is_day_off": is_weekend or holiday != "",
		"season": season_of(int(date["month"])),
		"tags": tags_of(int(date["month"])),
	}


## 월(1~12)의 계절 이름. 어느 계절에도 없으면 ""
static func season_of(month: int) -> String:
	_ensure_loaded()
	for season_name in _seasons:
		var months: Variant = _seasons[season_name]
		if months is Array:
			for m in months:
				if int(m) == month:
					return str(season_name)
	return ""


## 월(1~12)의 기후 태그 목록 (예: ["cold", "snow"])
static func tags_of(month: int) -> Array:
	_ensure_loaded()
	var tags: Variant = _month_tags.get(str(month), [])
	return (tags as Array).duplicate() if tags is Array else []


## 대사 변형 파일을 찾을 때 쓰는 키 목록. 계절 이름이 먼저, 그다음 기후 태그 (앞쪽이 우선)
static func variant_keys(game_day: int) -> Array:
	var date: Dictionary = get_date(game_day)
	var keys: Array = []
	if str(date["season"]) != "":
		keys.append(str(date["season"]))
	for tag in date["tags"]:
		keys.append(str(tag))
	return keys


## type: "workday"(공휴일이 아닌 평일), "weekend"(토일), "holiday"(공휴일), "day_off"(주말 또는 공휴일)
static func is_day_type(game_day: int, type: String) -> bool:
	var date: Dictionary = get_date(game_day)
	match type:
		"workday":
			return not date["is_day_off"]
		"weekend":
			return date["is_weekend"]
		"holiday":
			return date["holiday"] != ""
		"day_off":
			return date["is_day_off"]
	push_warning("GameCalendar: 알 수 없는 날 종류: %s" % type)
	return false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var start: String = DEFAULT_START

	var data: Variant = null
	if FileAccess.file_exists(DATA_PATH):
		data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if data is Dictionary:
		start = str(data.get("start_date", DEFAULT_START))
		var holidays: Variant = data.get("holidays", {})
		if holidays is Dictionary:
			_holidays = holidays
		var seasons: Variant = data.get("seasons", {})
		if seasons is Dictionary and not (seasons as Dictionary).is_empty():
			_seasons = seasons
		var month_tags: Variant = data.get("month_tags", {})
		if month_tags is Dictionary and not (month_tags as Dictionary).is_empty():
			_month_tags = month_tags
	else:
		push_error("GameCalendar: 달력 데이터를 읽을 수 없습니다: %s" % DATA_PATH)

	_start_unix = Time.get_unix_time_from_datetime_string(start)
