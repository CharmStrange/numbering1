extends Control

const DIALOGUE_PATH: String = "res://resources/dialogues/opening.json"   # 실제 경로로
const NEXT_SCREEN: StringName = &"world1"

@onready var portrait: TextureRect = $Portrait
@onready var background: TextureRect = $Background
@onready var dialogue_box: DialogueBox = $DialogueBox

var _runner: DialogueRunner = DialogueRunner.new()
var _finished: bool = false
var _load_failed: bool = false

const BG_FADE_TIME: float = 0.3   # 0이면 페이드 없이 즉시 교체
var _current_bg: String = ""
var _bg_initialized: bool = false
var _bg_tween: Tween = null

func _ready() -> void:
	if not _runner.load_file(DIALOGUE_PATH):
		_load_failed = true
		return
	_next_line()


# ScreenManager가 전환을 마친 뒤 호출
func on_entered() -> void:
	# 전환 중에는 넘어갈 수 없었던 경우(로드 실패, 이미 끝난 대사)를 여기서 처리
	if _load_failed or _runner.is_finished():
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _finished or _load_failed:
		return

	if event.is_action_pressed(&"advance"):
		get_viewport().set_input_as_handled()
		if dialogue_box.is_typing():
			dialogue_box.complete_line()
		else:
			_next_line()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		ScreenManager.push_overlay(&"game_pause")


func _change_background(line: Dictionary) -> void:
	# background 키가 없으면 기존 배경 유지
	if not line.has("background"):
		return

	var path: String = str(line["background"])
	if _bg_initialized and path == _current_bg:
		return   # 같은 배경이면 아무것도 하지 않음

	var tex: Texture2D = null
	if path != "":
		if not ResourceLoader.exists(path):
			push_warning("Opening: 배경 파일이 없습니다: %s" % path)
			return
		tex = load(path) as Texture2D
		if tex == null:
			push_warning("Opening: 이미지가 아닌 파일입니다: %s" % path)
			return

	var first: bool = not _bg_initialized
	_bg_initialized = true
	_current_bg = path

	if _bg_tween:
		_bg_tween.kill()

	# 첫 설정이거나 페이드를 끄면 즉시 교체
	if first or BG_FADE_TIME <= 0.0:
		background.texture = tex
		background.modulate.a = 1.0
		return

	_bg_tween = create_tween()
	_bg_tween.tween_property(background, "modulate:a", 0.0, BG_FADE_TIME)
	_bg_tween.tween_callback(func() -> void: background.texture = tex)
	_bg_tween.tween_property(background, "modulate:a", 1.0, BG_FADE_TIME)


func _next_line() -> void:
	var line: Dictionary = _runner.advance()
	if _runner.is_finished():
		_finish()
		return

	var speaker: Dictionary = Speakers.get_speaker(line.get("speaker", ""))
	var text: String = line.get("text", "")

	# 대사에 지정된 배경으로 변경
	_change_background(line)

	# 중앙 초상은 화자의 초상. 내레이션이면 숨김
	var face: Texture2D = speaker.get("portrait", null)
	portrait.visible = face != null
	if face != null:
		portrait.texture = face

	dialogue_box.show_line(speaker, text)


func _finish() -> void:
	# 전환 중이면 보류한다. on_entered()가 다시 호출한다
	if _finished or ScreenManager.is_transitioning():
		return
	_finished = true
	ScreenManager.show_screen(NEXT_SCREEN)
