extends Node

# 진행 데이터와 규칙을 한 곳에 모은 Autoload. 화면과 UI를 전혀 모른다.
# 값은 항상 이 파일의 함수를 통해서만 바꾼다.

signal state_changed   # 값이 바뀐 뒤 한 번 (묶음 변경은 끝났을 때 한 번만)
signal resource_changed(res_name: StringName, value: int, delta: int)
signal stat_changed(stat_name: StringName, value: int, delta: int)
signal affinity_changed(id: StringName, value: int)
signal clue_added(id: StringName)
signal flag_changed(key: StringName, value: Variant)
signal slots_changed(slots: int)
signal week_changed(new_week: int)
signal day_changed(new_day: int)
signal confrontation_changed(id: StringName, status: StringName)

const SAVE_VERSION: int = 5
const SLOTS_PER_DAY: int = 2
const DAYS_PER_WEEK: int = 7
const TOTAL_WEEKS: int = 4
const TOTAL_DAYS: int = TOTAL_WEEKS * DAYS_PER_WEEK
const TIME_IDS: Array[String] = ["day", "evening"]    # 조건 데이터에서 쓰는 이름
const TIME_NAMES: Array[String] = ["낮", "저녁"]      # 표시용 이름
# ---------- 경제: 월 청구, 식사 ----------
const BILL_CYCLE_DAYS: int = 28                       # 청구일 = 이 값의 배수인 날의 하루 끝 (4주 구성에서는 마지막 날)
const BILLS: Array[Dictionary] = [                    # 계약서(contract.json)의 내용과 맞춘다
	{"id": "rent", "name": "월세", "amount": 50000},
	{"id": "fees", "name": "공용 관리비", "amount": 15000},
]
const OVERDUE_MIND_PENALTY: int = 2                   # 청구액을 다 못 냈을 때 마음 감소. 못 낸 금액은 debt로 이월된다
const MEAL_PER_DAY: int = 1                           # 하루 끝에 소비하는 식량(끼)
const KONBINI_MEAL_COST: int = 1000                   # 식량이 없을 때 자동으로 사 먹는 도시락 값
const HUNGER_MAX: int = 5

# ---------- 수면 회복 ----------
const SLEEP_STAMINA: int = 2          # 기본 체력 회복
const SLEEP_MIND: int = 1             # 기본 마음 회복
const SLEEP_EARLY_BONUS: int = 1      # 시간 칸이 남은 채 일찍 자면 체력 추가
const SLEEP_DEEP_BONUS: int = 1       # 체력이 1 이하로 떨어진 날의 깊은 잠 (악순환 방지)

# ---------- 컨디션 ----------
# 점수 = 체력 x 0.6 + 마음 x 0.4 - 굶은 날 x 1.5 (0~10). 위에서부터 처음 맞는 등급이 현재 컨디션.
# 체력이 0이면 점수와 상관없이 탈진
const CONDITION_WEIGHT_STAMINA: float = 0.6
const CONDITION_WEIGHT_MIND: float = 0.4
const HUNGER_SCORE_PENALTY: float = 1.5
const CONDITION_TIERS: Array[Dictionary] = [
	{"id": "good", "name": "활력", "min_score": 7.0, "xp_mult": 1.25, "pay_mult": 1.1},
	{"id": "normal", "name": "보통", "min_score": 3.5, "xp_mult": 1.0, "pay_mult": 1.0},
	{"id": "tired", "name": "피곤", "min_score": 2.0, "xp_mult": 0.85, "pay_mult": 0.9},
	{"id": "exhausted", "name": "탈진", "min_score": -99.0, "xp_mult": 0.6, "pay_mult": 0.75},
]
const HEAVY_TAGS: Array[String] = ["work", "study", "errand"]   # 탈진하면 시간이 한 칸 더 드는 행동

# ---------- 반복 행동 ----------
# 최근 N번의 행동 안에 같은 행동이 몇 번 있었는가 -> 경험치·휴식 효율 배율 (인덱스 = 횟수)
const REPEAT_WINDOW: int = 4
const REPEAT_FADE: Array[float] = [1.0, 1.0, 0.8, 0.6, 0.45]
const BURNOUT_STREAK: int = 3          # work 태그 행동이 이만큼 이어지면 마음 소모 +1

# ---------- 능력치 보너스 ----------
# stat이 level 이상이면, 행동의 tags 중 하나라도 일치할 때 적용.
# cost: 소모 증감(음수 = 경감), pay_mult/xp_mult/money_mult: 배율
const STAT_PERKS: Array[Dictionary] = [
	{"stat": &"japanese", "level": 4, "tags": ["errand"], "cost": {&"mind": -1}, "note": "일본어 실력: 관공서 일이 덜 부담스럽다"},
	{"stat": &"observation", "level": 4, "tags": ["shop"], "money_mult": 0.9, "note": "관찰력: 싸게 사는 요령"},
	{"stat": &"rapport", "level": 4, "tags": ["work"], "pay_mult": 1.1, "note": "친화력: 팁과 수당"},
	{"stat": &"composure", "level": 4, "tags": ["work", "errand"], "cost": {&"mind": -1}, "note": "침착함: 긴장이 덜하다"},
	{"stat": &"composure", "level": 7, "tags": ["work"], "cost": {&"stamina": -1}, "note": "침착함: 일에 요령이 붙었다"},
]

const SCHEDULE_CONDITIONS: Array[String] = ["day_type", "time"]
const AFFINITY_MAX: int = 10

# 자원과 능력치의 정의 표: 이름 -> 최소, 최대, 시작값
const RESOURCE_DEFS: Dictionary = {
	&"money": {"min": 0, "max": 9999999, "start": 200000},
	&"stamina": {"min": 0, "max": 10, "start": 5},
	&"mind": {"min": 0, "max": 10, "start": 2},
	&"food": {"min": 0, "max": 14, "start": 3},   # 집에 있는 식사 횟수(끼)
}

# hidden: true인 능력치는 UI에 숫자를 보이지 않는다 (이 파일은 UI를 모르므로 표시는 화면 쪽이 is_stat_hidden()으로 거른다)
const STAT_DEFS: Dictionary = {
	&"japanese": {"min": 0, "max": 10, "start": 1, "hidden": true},
	&"observation": {"min": 0, "max": 10, "start": 0, "hidden": true},
	&"rapport": {"min": 0, "max": 10, "start": 0, "hidden": true},
	&"composure": {"min": 0, "max": 10, "start": 0, "hidden": true},
}

# 레벨 L에서 L+1로 오르는 데 필요한 경험치 (인덱스 = 현재 레벨).
# 0->10 합계 65. 반복 행동이 2점이면 네 능력치를 모두 채우는 데 슬롯이 부족하도록 잡은 값
const XP_TO_NEXT: Array[int] = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11]

# 시간
var day: int = 1                       # 게임 일수 (1부터). 실제 날짜는 GameCalendar가 계산한다
var week: int:                         # 일수에서 계산하는 읽기 전용 값
	get:
		@warning_ignore("integer_division")
		return (day - 1) / DAYS_PER_WEEK + 1
var slots_left: int = SLOTS_PER_DAY    # 오늘 남은 시간 칸
var week_started: bool = false
var day_started: bool = false          # 오늘의 day_start 이벤트 확인을 마쳤는가
# 행동이 시작될 때의 시간대 ("day"/"evening"). 행동은 대사보다 먼저 시간 칸을 쓰므로, 이 값이 없으면 낮 행동의 대사와 외출 장면이
# 저녁으로 판정된다. 행동 중(대사·외출 장면)에만 값이 있고, 허브로 돌아오면 end_activity()가 비운다. 저장하지 않는다
var activity_time: String = ""

# 수치
var resources: Dictionary = {}
var stats: Dictionary = {}
var stat_xp: Dictionary = {}         # 능력치 id -> 현재 레벨에서 쌓인 경험치 (float. 화면에 내보내지 않는다)
var affinity: Dictionary = {}        # 인물 id -> 정수

# 기록 (집합처럼 사용: id -> true)
var clues: Dictionary = {}
var inspected: Dictionary = {}
var seen_events: Dictionary = {}

# 진행
var flags: Dictionary = {}
var confrontations: Dictionary = {}  # 대립 존재 id -> 상태

# 생활 상태
var hunger: int = 0                  # 연속으로 끼니를 거른 날 수
var debt: int = 0                    # 못 낸 청구액 (다음 청구일에 이월)
var recent_actions: Array[String] = []   # 최근 행동 id (오래된 것이 앞). 반복 효율 계산용

# 행동 횟수. 키는 행동 id와 "tag:태그". 조건 count_min / count_max와 주간 목표가 읽는다
var counts_total: Dictionary = {}
var counts_week: Dictionary = {}     # 주가 끝날 때 비운다
var counts_day: Dictionary = {}      # 하루가 끝날 때 비운다

var _batch_depth: int = 0


func _ready() -> void:
	reset()


func reset() -> void:
	day = 1
	slots_left = SLOTS_PER_DAY
	week_started = false
	day_started = false
	activity_time = ""
	hunger = 0
	debt = 0
	recent_actions.clear()
	counts_total.clear()
	counts_week.clear()
	counts_day.clear()
	resources = _make_start_values(RESOURCE_DEFS)
	stats = _make_start_values(STAT_DEFS)
	stat_xp.clear()
	affinity.clear()
	clues.clear()
	inspected.clear()
	seen_events.clear()
	flags.clear()
	confrontations.clear()
	# 허브가 외출 중에 맡겨 둔 임시 표시값은 새 게임과 불러오기에서 버린다 (남아 있으면 엉뚱한 변화가 표시된다)
	var screen_manager: Node = get_node_or_null("/root/ScreenManager")
	if screen_manager != null:
		for key in [&"hub_view", &"hub_aff"]:
			if screen_manager.has_meta(key):
				screen_manager.remove_meta(key)
	_notify()


# ---------- 자원, 능력치, 인연 ----------

func get_resource(res_name: StringName) -> int:
	return int(resources.get(res_name, 0))


func get_stat(stat_name: StringName) -> int:
	return int(stats.get(stat_name, 0))


func get_affinity(id: StringName) -> int:
	return int(affinity.get(id, 0))


## 실제로 변한 값을 돌려준다 (범위에서 잘리면 요청한 증감과 다를 수 있음)
func change_resource(res_name: StringName, delta: int) -> int:
	var actual: int = _apply_delta(resources, RESOURCE_DEFS, res_name, delta)
	if actual != 0:
		resource_changed.emit(res_name, get_resource(res_name), actual)
		_notify()
	return actual

## 실제로 변한 값을 돌려준다 (범위에서 잘리면 요청한 증감과 다를 수 있음)
func change_stat(stat_name: StringName, delta: int) -> int:
	var actual: int = _apply_delta(stats, STAT_DEFS, stat_name, delta)
	if actual != 0:
		stat_changed.emit(stat_name, get_stat(stat_name), actual)
		_notify()
	return actual

## 숨김 경험치를 쌓고 필요하면 레벨을 올린다. 레벨업은 change_stat을 거치므로 stat_changed가 그대로 나간다.
## 경험치는 소수(컨디션·반복 보정 때문)이며 0.01 단위로 맞춘다.
## 돌려주는 값: {"levels": 오른 레벨 수, "new_level": 현재 레벨}
func train_stat(stat_name: StringName, xp: float) -> Dictionary:
	if not STAT_DEFS.has(stat_name):
		push_warning("GameState: 정의되지 않은 항목: %s" % stat_name)
		return {"levels": 0, "new_level": 0}
	var max_level: int = int(STAT_DEFS[stat_name]["max"])
	var level: int = get_stat(stat_name)
	var pool: float = snappedf(float(stat_xp.get(stat_name, 0.0)) + maxf(xp, 0.0), 0.01)
	var levels: int = 0
	while level + levels < max_level and pool >= float(_xp_needed(level + levels)) - 0.001:
		pool = maxf(pool - float(_xp_needed(level + levels)), 0.0)
		levels += 1
	# 만렙에서는 경험치를 남기지 않는다 (저장 파일이 쓸데없이 커지지 않게)
	if level + levels >= max_level:
		pool = 0.0
	_batch_depth += 1
	stat_xp[stat_name] = snappedf(pool, 0.01)
	if levels > 0:
		change_stat(stat_name, levels)
	_batch_depth -= 1
	_notify()
	return {"levels": levels, "new_level": get_stat(stat_name)}


func is_stat_hidden(stat_name: StringName) -> bool:
	return bool(STAT_DEFS.get(stat_name, {}).get("hidden", false))


## 실제로 변한 값을 돌려준다 (범위에서 잘리면 요청한 증감과 다를 수 있음)
func change_affinity(id: StringName, delta: int) -> int:
	var old: int = get_affinity(id)
	var new_value: int = clampi(old + delta, 0, AFFINITY_MAX)
	affinity[id] = new_value
	if new_value != old:
		affinity_changed.emit(id, new_value)
		_notify()
	return new_value - old


# ---------- 단서, 조사 기록, 이벤트, 플래그 ----------

## 새로 얻었으면 true, 이미 있던 단서면 false
func add_clue(id: StringName) -> bool:
	if clues.has(id):
		return false
	clues[id] = true
	clue_added.emit(id)
	_notify()
	return true

## 
func has_clue(id: StringName) -> bool:
	return clues.has(id)

## 
func mark_inspected(id: StringName) -> bool:
	if inspected.has(id):
		return false
	inspected[id] = true
	_notify()
	return true

## 
func is_inspected(id: StringName) -> bool:
	return inspected.has(id)

## 
func mark_event_seen(id: StringName) -> void:
	if seen_events.has(id):
		return
	seen_events[id] = true
	_notify()

## 
func has_seen_event(id: StringName) -> bool:
	return seen_events.has(id)

## 
func set_flag(key: StringName, value: Variant = true) -> void:
	if flags.has(key) and _same(flags[key], value):
		return
	flags[key] = value
	flag_changed.emit(key, value)
	_notify()

## 
func get_flag(key: StringName, fallback: Variant = null) -> Variant:
	return flags.get(key, fallback)

## 
func set_confrontation(id: StringName, status: StringName) -> void:
	confrontations[id] = status
	confrontation_changed.emit(id, status)
	_notify()

## 
func get_confrontation(id: StringName) -> StringName:
	return confrontations.get(id, &"untouched")


# ---------- 조건과 효과 ----------

## 모든 조건이 참이면 true. 상태만 읽고 바꾸지 않는다
func check(conditions: Array) -> bool:
	for cond in conditions:
		if not (cond is Dictionary):
			return false
		# 모든 조건에 "not": true를 붙이면 결과를 뒤집는다 (예: 춥지 않을 때만)
		if _check_one(cond) == bool(cond.get("not", false)):
			return false
	return true


## 조건의 값 목록. "values": [..] 또는 "value": x 둘 다 받는다
func _cond_values(cond: Dictionary) -> Array:
	var values: Variant = cond.get("values", null)
	if values is Array:
		return values
	if cond.has("value"):
		return [cond["value"]]
	return []


## 효과를 순서대로 적용하고 변화 목록을 돌려준다. 알림은 끝났을 때 한 번만
func apply(effects: Array) -> Array:
	var changes: Array = []
	_batch_depth += 1
	for eff in effects:
		if eff is Dictionary:
			var change: Dictionary = _apply_one(eff)
			if not change.is_empty():
				changes.append(change)
	_batch_depth -= 1
	_notify()
	return changes

## 
func _check_one(cond: Dictionary) -> bool:
	match str(cond.get("type", "")):
		"day_range":
			return day >= int(cond.get("from", 1)) and day <= int(cond.get("to", 9999))
		"day_type":
			return GameCalendar.is_day_type(day, str(cond.get("value", "")))
		"time":
			return get_time_id() == str(cond.get("value", ""))
		"season":
			# values: 계절 이름 (spring, summer, autumn, winter). 계절 구분은 calendar.json의 seasons
			var season_now: String = str(GameCalendar.get_date(day)["season"])
			for v in _cond_values(cond):
				if str(v) == season_now:
					return true
			return false
		"month":
			# values: 월 번호 (1~12). 달이 바뀌는 구간은 [11, 12, 1, 2]처럼 나열한다
			var month_now: int = int(GameCalendar.get_date(day)["month"])
			for v in _cond_values(cond):
				if int(v) == month_now:
					return true
			return false
		"climate":
			# values: 기후 태그 (cold, hot, rainy ...). 하나라도 지금 달에 있으면 참. 태그는 calendar.json의 month_tags
			var tags_now: Array = GameCalendar.get_date(day)["tags"]
			for v in _cond_values(cond):
				if tags_now.has(str(v)):
					return true
			return false
		"week_range":
			return week >= int(cond.get("from", 1)) and week <= int(cond.get("to", 9999))
		"flag":
			# 설정된 적 없는 플래그는 false로 본다 ("아직 안 했다" 조건용)
			return _same(get_flag(StringName(str(cond.get("key", ""))), false), cond.get("value", true))
		"clue":
			return has_clue(StringName(str(cond.get("id", ""))))
		"resource_min":
			return get_resource(StringName(str(cond.get("name", "")))) >= int(cond.get("value", 0))
		"stat_min":
			return get_stat(StringName(str(cond.get("name", "")))) >= int(cond.get("value", 0))
		"affinity_min":
			return get_affinity(StringName(str(cond.get("id", "")))) >= int(cond.get("value", 0))
		"resource_max":
			return get_resource(StringName(str(cond.get("name", "")))) <= int(cond.get("value", 0))
		"stat_max":
			return get_stat(StringName(str(cond.get("name", "")))) <= int(cond.get("value", 0))
		"weekday":
			# values: 요일 번호 배열 (0 = 일요일 ... 6 = 토요일)
			var allowed: Variant = cond.get("values", [])
			if not (allowed is Array):
				return false
			for v in allowed:
				if int(v) == int(GameCalendar.get_date(day)["weekday"]):
					return true
			return false
		"count_min":
			return get_count(str(cond.get("key", "")), str(cond.get("scope", "total"))) >= int(cond.get("value", 1))
		"count_max":
			return get_count(str(cond.get("key", "")), str(cond.get("scope", "total"))) <= int(cond.get("value", 0))
		"inspected":
			return is_inspected(StringName(str(cond.get("id", ""))))
		"clue_count_min":
			# 접두사가 같은 단서의 개수 (예: "haruka_")
			var prefix: String = str(cond.get("prefix", ""))
			var found: int = 0
			for clue_id in clues:
				if str(clue_id).begins_with(prefix):
					found += 1
			return found >= int(cond.get("value", 1))
		"condition":
			# value: 컨디션 등급 id. "at_least"가 true면 그 등급 이상, 아니면 정확히 그 등급
			return _condition_matches(str(cond.get("value", "")), bool(cond.get("at_least", false)))
		_:
			push_warning("GameState: 알 수 없는 조건 종류: %s" % str(cond.get("type")))
	return false

## 
func _apply_one(eff: Dictionary) -> Dictionary:
	var kind: String = str(eff.get("type", ""))
	match kind:
		"resource":
			var res_name := StringName(str(eff.get("name", "")))
			return {"type": kind, "name": res_name, "delta": change_resource(res_name, int(eff.get("delta", 0)))}
		"stat":
			var stat_name := StringName(str(eff.get("name", "")))
			return {"type": kind, "name": stat_name, "delta": change_stat(stat_name, int(eff.get("delta", 0)))}
		"train":
			# stat 효과와 달리 레벨이 아니라 경험치를 준다. 경험치 자체는 changes에 넣지 않는다
			var train_name := StringName(str(eff.get("name", "")))
			var result: Dictionary = train_stat(train_name, float(eff.get("xp", 0.0)))
			return {"type": kind, "name": train_name, "hidden": true, "leveled_up": result["levels"] > 0, "new_level": result["new_level"]}
		"affinity":
			var person := StringName(str(eff.get("id", "")))
			return {"type": kind, "id": person, "delta": change_affinity(person, int(eff.get("delta", 0)))}
		"clue":
			var clue_id := StringName(str(eff.get("id", "")))
			return {"type": kind, "id": clue_id, "is_new": add_clue(clue_id)}
		"flag":
			var key := StringName(str(eff.get("key", "")))
			set_flag(key, eff.get("value", true))
			return {"type": kind, "key": key}
		"start_event":
			# 이벤트 재생은 화면이 하므로 요청만 돌려준다
			return {"type": kind, "id": StringName(str(eff.get("id", "")))}
		_:
			push_warning("GameState: 알 수 없는 효과 종류: %s" % kind)
	return {}


# ---------- 컨디션 ----------

## 현재 컨디션: {"id", "name", "score", "xp_mult", "pay_mult", "hunger"}
func get_condition() -> Dictionary:
	var stamina: int = get_resource(&"stamina")
	var score: float = float(stamina) * CONDITION_WEIGHT_STAMINA + float(get_resource(&"mind")) * CONDITION_WEIGHT_MIND
	score -= float(hunger) * HUNGER_SCORE_PENALTY
	var tier: Dictionary = CONDITION_TIERS[CONDITION_TIERS.size() - 1]
	if stamina > 0:
		for candidate in CONDITION_TIERS:
			if score >= float(candidate["min_score"]):
				tier = candidate
				break
	return {
		"id": tier["id"], "name": tier["name"], "score": snappedf(score, 0.1),
		"xp_mult": float(tier["xp_mult"]), "pay_mult": float(tier["pay_mult"]), "hunger": hunger,
	}


func _condition_matches(tier_id: String, at_least: bool) -> bool:
	var current: String = str(get_condition()["id"])
	if not at_least:
		return current == tier_id
	# CONDITION_TIERS는 좋은 순서. 현재 등급의 위치가 요구 등급보다 같거나 앞이면 통과
	return _tier_index(current) <= _tier_index(tier_id)


func _tier_index(tier_id: String) -> int:
	for i in range(CONDITION_TIERS.size()):
		if CONDITION_TIERS[i]["id"] == tier_id:
			return i
	return CONDITION_TIERS.size()


# ---------- 행동 해석 ----------
#
# 행동 데이터(actions.json)는 "기본값"만 적고, 실제로 얼마나 드는지·얼마나 얻는지는 지금 상태로 계산한다.
#   slot_cost   기본 시간 칸 (기본 1)
#   full_day    true면 하루 전체(아침에만 가능)를 쓴다
#   tags        work / study / errand / shop / social / rest / leisure ... 보너스와 보정의 대상 구분
#   requires    {"stamina": 3} 처럼 효과 말고 따로 요구하는 최소 자원
#   modifiers   [{"if": [조건], "pay_mult", "xp_mult", "cost": {"stamina": 1}, "slot_delta": 1, "note": "표시 문구"}]
#   no_auto_requires  true면 소모 효과에서 자동으로 만드는 최소 자원 요구를 끈다
#
# 최소 자원 요구는 자동이다: 소모(음수 효과)가 있는 자원은 그만큼 있어야 한다. (체력 -2 행동 = 체력 2 이상 필요)

## 해석 결과(plan): {"slot_cost", "effects", "requires", "notes", "xp_mult", "pay_mult", "condition"}
## 상태를 바꾸지 않는다. UI의 미리 보기와 실제 실행이 같은 결과를 쓴다
func resolve_action(action: Dictionary) -> Dictionary:
	var tags: Array = action.get("tags", [])
	var tier: Dictionary = get_condition()
	var notes: Array[String] = []
	var xp_mult: float = float(tier["xp_mult"])
	var pay_mult: float = float(tier["pay_mult"])
	var money_mult: float = 1.0
	var cost_extra: Dictionary = {}     # 자원 -> 추가 소모(+) 또는 경감(-)
	var slot_cost: int = int(action.get("slot_cost", 1))
	var is_full_day: bool = bool(action.get("full_day", false))
	if is_full_day:
		slot_cost = SLOTS_PER_DAY

	# 1. 컨디션
	if str(tier["id"]) == "exhausted":
		notes.append("탈진: 효율 크게 감소")
		if not is_full_day and _has_any_tag(tags, HEAVY_TAGS):
			slot_cost += 1
			notes.append("몸이 무거워 시간이 한 칸 더 든다")
	elif str(tier["id"]) == "tired":
		notes.append("피곤: 효율 감소")
	elif str(tier["id"]) == "good":
		notes.append("활력: 효율 증가")
	if int(tier["hunger"]) > 0:
		notes.append("굶주림: 컨디션 하락 중")

	# 2. 행동 자체의 조건부 보정 (휴일 수당 등)
	for mod in action.get("modifiers", []):
		if not (mod is Dictionary) or not check(mod.get("if", [])):
			continue
		xp_mult *= float(mod.get("xp_mult", 1.0))
		pay_mult *= float(mod.get("pay_mult", 1.0))
		money_mult *= float(mod.get("money_mult", 1.0))
		slot_cost += int(mod.get("slot_delta", 0))
		for res_key in mod.get("cost", {}):
			_add_cost(cost_extra, StringName(str(res_key)), int(mod["cost"][res_key]))
		if str(mod.get("note", "")) != "":
			notes.append(str(mod["note"]))

	# 3. 능력치 보너스
	for perk in STAT_PERKS:
		if get_stat(perk["stat"]) < int(perk["level"]) or not _has_any_tag(tags, perk["tags"]):
			continue
		pay_mult *= float(perk.get("pay_mult", 1.0))
		xp_mult *= float(perk.get("xp_mult", 1.0))
		money_mult *= float(perk.get("money_mult", 1.0))
		for res_key in perk.get("cost", {}):
			_add_cost(cost_extra, res_key, int(perk["cost"][res_key]))
		notes.append(str(perk["note"]))

	# 4. 반복: 같은 행동이 이어질수록 경험치·휴식 효율이 떨어지고, 일이 이어지면 지친다
	var action_id: String = str(action.get("id", ""))
	var streak: int = 0
	for past in recent_actions:
		if past == action_id:
			streak += 1
	var fade: float = REPEAT_FADE[mini(streak, REPEAT_FADE.size() - 1)]
	if fade < 1.0:
		notes.append("같은 행동의 반복: 효율 x%.2f" % fade)
	if "work" in tags and streak >= BURNOUT_STREAK:
		_add_cost(cost_extra, &"mind", 1)
		notes.append("같은 일이 이어져 마음이 더 든다")

	# 5. 효과에 반영
	var effects: Array = []
	var seen_cost: Dictionary = {}
	for raw in action.get("effects", []):
		if not (raw is Dictionary):
			continue
		var eff: Dictionary = (raw as Dictionary).duplicate()
		match str(eff.get("type", "")):
			"resource":
				var res := StringName(str(eff.get("name", "")))
				var delta: int = int(eff.get("delta", 0))
				if delta > 0:
					if res == &"money":
						delta = _round_money(float(delta) * pay_mult)
					elif "rest" in tags:
						delta = maxi(roundi(float(delta) * fade), 1)
				elif delta < 0:
					var cost: int = -delta + int(cost_extra.get(res, 0))
					if res == &"money":
						cost = _round_money(float(cost) * money_mult) if money_mult != 1.0 else cost
					delta = -maxi(cost, 0)
					seen_cost[res] = true
				eff["delta"] = delta
			"train":
				eff["xp"] = snappedf(float(eff.get("xp", 0.0)) * xp_mult * fade, 0.01)
		effects.append(eff)
	# 효과에 없던 자원이 보정으로 새로 소모되는 경우 (연속 근무의 마음 소모 등)
	for res in cost_extra:
		if int(cost_extra[res]) > 0 and not seen_cost.has(res):
			effects.append({"type": "resource", "name": str(res), "delta": -int(cost_extra[res])})

	# 6. 최소 자원 요구 (자동 + 명시)
	var requires: Dictionary = {}
	if not bool(action.get("no_auto_requires", false)):
		for eff in effects:
			if str(eff.get("type", "")) == "resource" and int(eff.get("delta", 0)) < 0:
				var need_res := StringName(str(eff.get("name", "")))
				requires[need_res] = maxi(int(requires.get(need_res, 0)), -int(eff["delta"]))
	var explicit: Variant = action.get("requires", {})
	if explicit is Dictionary:
		for k in explicit:
			var key := StringName(str(k))
			requires[key] = maxi(int(requires.get(key, 0)), int(explicit[k]))

	return {
		"slot_cost": clampi(slot_cost, 1, SLOTS_PER_DAY),
		"effects": effects, "requires": requires, "notes": notes,
		"xp_mult": xp_mult * fade, "pay_mult": pay_mult, "condition": tier,
	}


## 지금 할 수 있는가: {"ok", "reason", "plan"}
func can_do_action(action: Dictionary) -> Dictionary:
	var plan: Dictionary = resolve_action(action)
	return _judge(action, plan)


func _judge(action: Dictionary, plan: Dictionary) -> Dictionary:
	if bool(action.get("full_day", false)) and slots_left < SLOTS_PER_DAY:
		return {"ok": false, "reason": "하루 전체가 필요", "plan": plan}
	if slots_left < int(plan["slot_cost"]):
		return {"ok": false, "reason": "시간 부족", "plan": plan}
	# 튜토리얼 중에는 요일·시간 제한을 무시한다 (튜토리얼이 요구하는 행동이 막히지 않게)
	var in_tutorial: bool = not bool(get_flag(&"hub_tutorial_done", false))
	var reasons: PackedStringArray = []
	for cond in action.get("conditions", []):
		if in_tutorial and cond is Dictionary and str(cond.get("type", "")) in SCHEDULE_CONDITIONS:
			continue
		if not check([cond]):
			var reason: String = _describe_unmet(cond)
			if not reasons.has(reason):
				reasons.append(reason)
	var requires: Dictionary = plan["requires"]
	for res in requires:
		if get_resource(res) < int(requires[res]):
			var short: String = _describe_short(res)
			if not reasons.has(short):
				reasons.append(short)
	if not reasons.is_empty():
		return {"ok": false, "reason": ", ".join(reasons), "plan": plan}
	return {"ok": true, "reason": "", "plan": plan}


## 만족하지 못한 조건의 짧은 설명 (버튼에 표시)
func _describe_unmet(cond: Variant) -> String:
	if cond is Dictionary:
		var value: String = str(cond.get("value", ""))
		match str(cond.get("type", "")):
			"day_type":
				return {"workday": "평일만", "weekend": "주말만", "holiday": "공휴일만", "day_off": "휴일만"}.get(value, "조건 미충족")
			"time":
				var index: int = TIME_IDS.find(value)
				return "%s만" % TIME_NAMES[index] if index >= 0 else "조건 미충족"
			"resource_min":
				return _describe_short(StringName(str(cond.get("name", ""))))
			"stat_min":
				return "더 익숙해져야 함"
			"weekday":
				return "오늘은 자리에 없음"
			"count_max":
				return {"day": "오늘은 이미 했다", "week": "이번 주는 이미 했다"}.get(str(cond.get("scope", "total")), "더는 할 수 없음")
	return "조건 미충족"


func _describe_short(res: StringName) -> String:
	return {"money": "돈 부족", "stamina": "체력 부족", "mind": "마음 부족", "food": "식량 부족"}.get(str(res), "자원 부족")


## 시간 칸을 소모하고 해석된 효과를 적용한다. 거부되면 ok가 false
func do_action(action: Dictionary) -> Dictionary:
	var plan: Dictionary = resolve_action(action)
	var verdict: Dictionary = _judge(action, plan)
	if not verdict["ok"]:
		return {"ok": false, "reason": verdict["reason"], "changes": [], "plan": plan}

	_batch_depth += 1
	activity_time = TIME_IDS[get_time_index()]   # 칸을 쓰기 전의 시간대를 행동이 끝날 때까지 지킨다
	slots_left -= int(plan["slot_cost"])
	slots_changed.emit(slots_left)
	var changes: Array = apply(plan["effects"])
	recent_actions.append(str(action.get("id", "")))
	while recent_actions.size() > REPEAT_WINDOW:
		recent_actions.pop_front()
	_count_action(action)
	_batch_depth -= 1
	_notify()
	return {"ok": true, "reason": "", "changes": changes, "plan": plan}


func _has_any_tag(tags: Array, wanted: Array) -> bool:
	for tag in wanted:
		if tag in tags:
			return true
	return false


func _add_cost(table: Dictionary, res: StringName, amount: int) -> void:
	table[res] = int(table.get(res, 0)) + amount


func _round_money(value: float) -> int:
	return roundi(value / 100.0) * 100


# ---------- 행동 횟수 ----------

## scope: "total" | "week" | "day". key: 행동 id 또는 "tag:work" 같은 태그 키
func get_count(key: String, scope: String = "total") -> int:
	match scope:
		"week":
			return int(counts_week.get(key, 0))
		"day":
			return int(counts_day.get(key, 0))
	return int(counts_total.get(key, 0))


func _count_action(action: Dictionary) -> void:
	var keys: Array[String] = [str(action.get("id", ""))]
	for tag in action.get("tags", []):
		keys.append("tag:" + str(tag))
	for key in keys:
		counts_total[key] = int(counts_total.get(key, 0)) + 1
		counts_week[key] = int(counts_week.get(key, 0)) + 1
		counts_day[key] = int(counts_day.get(key, 0)) + 1


# ---------- 장면 선택 ----------
#
# 행동·이벤트·장소의 "장면 목록": [{"id": 대사 파일, "if": [조건], "once": true, "random": true, "effects": [...]}]
#   위에서부터 조건을 만족하는 첫 일반 장면을 고른다 (once: 한 번 본 장면은 건너뜀. cooldown_days: N일에 한 번만).
#   일반 장면이 없으면 random 장면들 중 하나를 무작위로 고른다. random_chance보다 운이 나쁘면 아무것도 고르지 않는다.
# 골라진 장면을 "봤다"고 기록하는 것은 mark_scene_seen()으로 호출한 쪽이 한다.

func pick_scene(entries: Array, random_chance: float = 1.0) -> Dictionary:
	var pool: Array = []
	for raw in entries:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		if bool(entry.get("once", false)) and bool(get_flag(_scene_flag(entry), false)):
			continue
		# cooldown_days: 한 번 본 뒤 N일이 지나야 다시 나온다 (1이면 하루에 한 번). 반복 보상 장면에 쓴다
		var cooldown: int = int(entry.get("cooldown_days", 0))
		if cooldown > 0 and day - int(get_flag(_scene_last_flag(entry), -999999)) < cooldown:
			continue
		if not check(entry.get("if", [])):
			continue
		if bool(entry.get("random", false)):
			pool.append(entry)
		else:
			return entry
	if pool.is_empty() or randf() >= random_chance:
		return {}
	return pool[randi() % pool.size()]


func mark_scene_seen(entry: Dictionary) -> void:
	if bool(entry.get("once", false)):
		set_flag(_scene_flag(entry))
	if int(entry.get("cooldown_days", 0)) > 0:
		set_flag(_scene_last_flag(entry), day)


func _scene_last_flag(entry: Dictionary) -> StringName:
	return StringName("scene_last_" + str(entry.get("id", "")))


func _scene_flag(entry: Dictionary) -> StringName:
	return StringName("seen_scene_" + str(entry.get("id", "")))


# ---------- 시간 ----------

## 
func mark_week_started() -> void:
	if week_started:
		return
	week_started = true
	_notify()


## 지금 시간대 (0 = 낮, 1 = 저녁)
func get_time_index() -> int:
	return clampi(SLOTS_PER_DAY - slots_left, 0, SLOTS_PER_DAY - 1)


## 지금 시간대. 행동 중이면 그 행동이 시작된 시간대를 돌려준다 (조건 "time"이 읽는다)
func get_time_id() -> String:
	if activity_time != "":
		return activity_time
	return TIME_IDS[get_time_index()]


## 행동이 끝나 허브로 돌아왔을 때 부른다. 이후의 시간대는 남은 칸으로 계산한다
func end_activity() -> void:
	activity_time = ""


func is_last_day_of_week() -> bool:
	return day % DAYS_PER_WEEK == 0


## 정해진 기간이 모두 지났는가
func is_over() -> bool:
	return day > TOTAL_DAYS


## 오늘의 day_start 이벤트 확인을 마쳤다고 기록한다 (한 번만)
func mark_day_started() -> void:
	if day_started:
		return
	day_started = true
	_notify()


## 다음 청구: {"day", "days_left", "amount", "affordable"}
func get_bill_status() -> Dictionary:
	@warning_ignore("integer_division")
	var due_day: int = ((day - 1) / BILL_CYCLE_DAYS + 1) * BILL_CYCLE_DAYS
	var amount: int = debt
	for bill in BILLS:
		amount += int(bill["amount"])
	return {"day": due_day, "days_left": due_day - day, "amount": amount, "affordable": get_resource(&"money") >= amount}


## 하루 종료 정산: 식사 -> 청구 -> 수면 회복 -> 날짜 증가. 결과를 돌려준다
## {"ended_day", "new_day", "week_ended", "meal": {"kind": home/konbini/skipped, "cost"},
##  "bill": {"due", "total", "paid", "unpaid"}, "sleep": {"stamina", "mind", "oversleep"}}
func end_day() -> Dictionary:
	var ended_day: int = day
	var week_ended: bool = is_last_day_of_week()
	var stamina_before: int = get_resource(&"stamina")
	var unused_slots: int = slots_left
	_batch_depth += 1

	var meal: Dictionary = _settle_meal()
	var bill: Dictionary = _settle_bills(ended_day)
	var sleep: Dictionary = _settle_sleep(meal, stamina_before, unused_slots)

	if week_ended:
		week_started = false
		counts_week.clear()
	counts_day.clear()
	day += 1
	day_started = false
	activity_time = ""
	slots_left = SLOTS_PER_DAY - (1 if sleep["oversleep"] else 0)   # 늦잠을 자면 오늘 낮이 사라진다
	_batch_depth -= 1
	day_changed.emit(day)
	if week_ended:
		week_changed.emit(week)
	slots_changed.emit(slots_left)
	_notify()
	return {"ended_day": ended_day, "new_day": day, "week_ended": week_ended, "meal": meal, "bill": bill, "sleep": sleep}


## 식량 -> (없으면) 편의점 도시락 -> (돈도 없으면) 거른다
func _settle_meal() -> Dictionary:
	if get_resource(&"food") >= MEAL_PER_DAY:
		change_resource(&"food", -MEAL_PER_DAY)
		hunger = 0
		return {"kind": "home", "cost": 0}
	if get_resource(&"money") >= KONBINI_MEAL_COST:
		change_resource(&"money", -KONBINI_MEAL_COST)
		hunger = 0
		return {"kind": "konbini", "cost": KONBINI_MEAL_COST}
	hunger = mini(hunger + 1, HUNGER_MAX)
	return {"kind": "skipped", "cost": 0}


## 청구일이면 월세와 관리비(+이월분)를 낸다. 모자라면 낼 수 있는 만큼 내고 나머지는 debt로 남긴다
func _settle_bills(ended_day: int) -> Dictionary:
	if ended_day % BILL_CYCLE_DAYS != 0:
		return {"due": false, "total": 0, "paid": 0, "unpaid": 0}
	var total: int = debt
	for bill in BILLS:
		total += int(bill["amount"])
	var paid: int = -change_resource(&"money", -mini(total, get_resource(&"money")))
	debt = total - paid
	if debt > 0:
		change_resource(&"mind", -OVERDUE_MIND_PENALTY)
		set_flag(&"bill_overdue", true)
	else:
		set_flag(&"bill_overdue", false)
	return {"due": true, "total": total, "paid": paid, "unpaid": debt}


## 수면 회복. 일찍 잘수록, 바닥까지 지쳤을수록 더 회복하고, 굶으면 덜 회복한다
func _settle_sleep(meal: Dictionary, stamina_before: int, unused_slots: int) -> Dictionary:
	var stamina_gain: int = SLEEP_STAMINA
	var mind_gain: int = SLEEP_MIND
	if unused_slots > 0:
		stamina_gain += SLEEP_EARLY_BONUS
	if stamina_before <= 1:
		stamina_gain += SLEEP_DEEP_BONUS
	match str(meal["kind"]):
		"konbini":
			mind_gain -= 1         # 도시락은 배는 채워도 마음은 못 채운다
		"skipped":
			stamina_gain -= 1
			mind_gain -= 1
	if hunger >= 2:
		stamina_gain -= 1
	stamina_gain = maxi(stamina_gain, 0)
	var actual_stamina: int = change_resource(&"stamina", stamina_gain)
	var actual_mind: int = change_resource(&"mind", mind_gain)
	return {"stamina": actual_stamina, "mind": actual_mind, "oversleep": stamina_before <= 0}


## 표시용 날짜. GameCalendar의 결과에 주차와 시간대를 더한다
func get_calendar() -> Dictionary:
	var date: Dictionary = GameCalendar.get_date(day)
	date["week"] = week
	date["time_name"] = TIME_NAMES[get_time_index()]
	return date


# ---------- 저장용 변환 ----------
## 
func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"day": day,
		"slots_left": slots_left,
		"week_started": week_started,
		"day_started": day_started,
		"hunger": hunger,
		"debt": debt,
		"recent_actions": recent_actions.duplicate(),
		"counts_total": counts_total.duplicate(),
		"counts_week": counts_week.duplicate(),
		"counts_day": counts_day.duplicate(),
		"resources": _stringify_keys(resources),
		"stats": _stringify_keys(stats),
		"stat_xp": _stringify_keys(stat_xp),
		"affinity": _stringify_keys(affinity),
		"clues": _set_to_array(clues),
		"inspected": _set_to_array(inspected),
		"seen_events": _set_to_array(seen_events),
		"flags": _stringify_keys(flags),
		"confrontations": _stringify_keys(confrontations),
	}


## 성공하면 true. 모르는 id는 무시하고, 값은 범위 안으로 맞춘다
func from_dict(data: Dictionary) -> bool:
	# 버전이 다르면 필드 구성이 달라 복원하지 않는다 (SaveManager도 같은 검사를 한다)
	var saved_version: int = int(data.get("version", 0))
	if saved_version != SAVE_VERSION:
		push_warning("GameState: 지원하지 않는 저장 버전: %s" % str(data.get("version")))
		return false

	_batch_depth += 1
	reset()   # 기본값으로 먼저 채우고 읽은 값으로 덮어쓴다
	day = maxi(int(data.get("day", 1)), 1)
	slots_left = clampi(int(data.get("slots_left", SLOTS_PER_DAY)), 0, SLOTS_PER_DAY)
	week_started = bool(data.get("week_started", false))
	day_started = bool(data.get("day_started", false))
	hunger = clampi(int(data.get("hunger", 0)), 0, HUNGER_MAX)
	debt = maxi(int(data.get("debt", 0)), 0)
	_restore_counts(counts_total, data.get("counts_total", {}))
	_restore_counts(counts_week, data.get("counts_week", {}))
	_restore_counts(counts_day, data.get("counts_day", {}))
	var recent: Variant = data.get("recent_actions", [])
	if recent is Array:
		for entry in recent:
			recent_actions.append(str(entry))
		while recent_actions.size() > REPEAT_WINDOW:
			recent_actions.pop_front()
	_restore_values(resources, RESOURCE_DEFS, data.get("resources", {}))
	_restore_values(stats, STAT_DEFS, data.get("stats", {}))
	_restore_stat_xp(data.get("stat_xp", {}))

	var aff: Variant = data.get("affinity", {})
	if aff is Dictionary:
		for k in aff:
			affinity[StringName(str(k))] = clampi(int(aff[k]), 0, AFFINITY_MAX)

	_restore_set(clues, data.get("clues", []))
	_restore_set(inspected, data.get("inspected", []))
	_restore_set(seen_events, data.get("seen_events", []))

	var fl: Variant = data.get("flags", {})
	if fl is Dictionary:
		for k in fl:
			var value: Variant = fl[k]
			# JSON은 모든 숫자를 float로 읽으므로 정수 값은 int로 되돌린다
			if value is float and value == floorf(value):
				value = int(value)
			flags[StringName(str(k))] = value

	var conf: Variant = data.get("confrontations", {})
	if conf is Dictionary:
		for k in conf:
			confrontations[StringName(str(k))] = StringName(str(conf[k]))

	_batch_depth -= 1
	day_changed.emit(day)
	week_changed.emit(week)
	slots_changed.emit(slots_left)
	_notify()
	return true


# ---------- 디버그 ----------
## 스킵으로 건너뛴 구간(계약 서명까지)의 결과를 채운다. 여러 번 불러도 한 번만 적용된다.
## 계약서의 효과(보증금 차감과 진행 플래그)는 contract.json에서 읽어 정상 진행과 똑같이 만든다.
const SKIP_CONTRACT_PATH: String = "res://resources/dialogues/contract.json"   # contract.gd의 CONTRACT_PATH와 같게
const SKIP_HUB_TUTORIAL: bool = true   # true면 스킵 뒤 허브 안내와 튜토리얼을 건너뛴다
func apply_skip_preset() -> void:
	_batch_depth += 1
	if not bool(get_flag(&"contract_signed", false)):
		apply(_skip_contract_effects())
	if SKIP_HUB_TUTORIAL:
		set_flag(&"hub_tutorial_done")
	set_flag(&"debug_skipped")   # 스킵을 거친 저장 파일 식별용
	_batch_depth -= 1
	_notify()


func _skip_contract_effects() -> Array:
	if not FileAccess.file_exists(SKIP_CONTRACT_PATH):
		push_warning("GameState: 스킵용 계약서가 없습니다: %s" % SKIP_CONTRACT_PATH)
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SKIP_CONTRACT_PATH))
	if data is Dictionary and data.get("effects") is Array:
		return data["effects"]
	return []

## 
func debug_print() -> void:
	print("--- GameState ---")
	print("day=%d week=%d (%s) slots=%d week_started=%s day_started=%s" % [day, week, str(get_calendar()), slots_left, str(week_started), str(day_started)])
	print("condition=", get_condition(), " hunger=", hunger, " debt=", debt, " recent=", recent_actions)
	print("counts_total=", counts_total, " week=", counts_week, " day=", counts_day)
	print("resources=", resources)
	print("stats=", stats)
	print("stat_xp=", stat_xp)
	print("affinity=", affinity)
	print("clues=", clues.keys())
	print("inspected=", inspected.keys())
	print("seen_events=", seen_events.keys())
	print("flags=", flags)
	print("confrontations=", confrontations)


# ---------- 내부 도우미 ----------
## 
func _notify() -> void:
	if _batch_depth == 0:
		state_changed.emit()

## 타입이 달라도 에러 없이 비교한다. 숫자끼리(int/float), 문자열끼리(String/StringName)는 값으로 비교
func _same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return a == b
	if (a is String or a is StringName) and (b is String or b is StringName):
		return a == b
	return typeof(a) == typeof(b) and a == b

## 
func _make_start_values(defs: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in defs:
		out[key] = int(defs[key]["start"])
	return out


## 범위 안으로 맞춘 뒤 실제로 변한 값을 돌려준다
func _apply_delta(values: Dictionary, defs: Dictionary, key: StringName, delta: int) -> int:
	if not defs.has(key):
		push_warning("GameState: 정의되지 않은 항목: %s" % key)
		return 0
	var def: Dictionary = defs[key]
	var old: int = int(values.get(key, def["start"]))
	var new_value: int = clampi(old + delta, int(def["min"]), int(def["max"]))
	values[key] = new_value
	return new_value - old

## 
func _stringify_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		var value: Variant = src[k]
		out[str(k)] = str(value) if value is StringName else value   # JSON에는 StringName을 그대로 넣지 않는다
	return out

## 
func _set_to_array(src: Dictionary) -> Array:
	var out: Array = []
	for k in src:
		out.append(str(k))
	return out

## 
func _restore_values(target: Dictionary, defs: Dictionary, src: Variant) -> void:
	if not (src is Dictionary):
		return
	for k in src:
		var key := StringName(str(k))
		if defs.has(key):
			var def: Dictionary = defs[key]
			target[key] = clampi(int(src[k]), int(def["min"]), int(def["max"]))

func _restore_counts(target: Dictionary, src: Variant) -> void:
	if not (src is Dictionary):
		return
	for k in src:
		target[str(k)] = maxi(int(src[k]), 0)


## 경험치는 능력치 범위가 아니라 "다음 레벨까지 필요한 양 미만"으로 맞춘다
func _restore_stat_xp(src: Variant) -> void:
	if not (src is Dictionary):
		return
	for k in src:
		var key := StringName(str(k))
		if STAT_DEFS.has(key):
			stat_xp[key] = clampf(float(src[k]), 0.0, float(_xp_needed(get_stat(key))) - 0.01)


func _xp_needed(level: int) -> int:
	return XP_TO_NEXT[clampi(level, 0, XP_TO_NEXT.size() - 1)]

## 
func _restore_set(target: Dictionary, src: Variant) -> void:
	if not (src is Array):
		return
	for v in src:
		target[StringName(str(v))] = true
