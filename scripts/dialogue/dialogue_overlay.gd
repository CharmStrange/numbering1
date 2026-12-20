extends Control

signal finished   # overlay 모드에서만 발생한다

const DIALOGUE_DIR: String = "res://resources/dialogues/"   # 실제 대사 폴더에 맞게 수정

@onready var backdrop: ColorRect = $Backdrop
@onready var background: TextureRect = $Background
@onready var portrait: TextureRect = $Portrait
@onready var dialogue_box: DialogueBox = $DialogueBox

var _dialogue_id: String = ""
var _is_screen: bool = false
var _next: StringName = &""
var _background_path: String = ""

var _runner: DialogueRunner = DialogueRunner.new()
var _closing: bool = false


# ScreenManager가 add_child 전에 호출. 파라미터는 dialogue_id만 필수
#   dialogue_id : 읽을 대사 파일 이름 (확장자 제외)
#   mode        : "overlay"(기본) 또는 "screen"
#   next        : screen 모드에서 끝난 뒤 이동할 화면 id
#   background  : screen 모드의 배경 이미지 경로 (없으면 대사 파일 header의 background)
func setup(params: Dictionary) -> void:
	_dialogue_id = str(params.get("dialogue_id", ""))
	_is_screen = str(params.get("mode", "overlay")) == "screen"
	_next = StringName(str(params.get("next", "")))
	_background_path = str(params.get("background", ""))


func _ready() -> void:
	if not _runner.load_file(DIALOGUE_DIR + _dialogue_id + ".json"):
		_request_close()
		return
	_apply_mode()
	_next_line()


# screen 모드: 전환 중에 대사가 끝나면(로드 실패 등) 화면을 바꿀 수 없으므로 전환 후에 닫는다
func on_entered() -> void:
	if _closing:
		_do_close()


func _unhandled_input(event: InputEvent) -> void:
	if _closing:
		return

	if event.is_action_pressed(&"advance"):
		get_viewport().set_input_as_handled()
		if dialogue_box.is_typing():
			dialogue_box.complete_line()
		else:
			_next_line()
	elif _is_screen and event.is_action_pressed(&"ui_cancel"):
		# 화면 모드에서만 Esc로 설정을 연다
		get_viewport().set_input_as_handled()
		ScreenManager.push_overlay(&"setting")


# 모드에 따라 배경 계층을 켜고 끈다
func _apply_mode() -> void:
	backdrop.visible = _is_screen
	background.visible = false
	portrait.visible = false
	if not _is_screen:
		return

	var path: String = _background_path
	if path == "":
		path = str(_runner.header.get("background", ""))
	if path == "":
		return
	if not ResourceLoader.exists(path):
		push_warning("Dialogue: 배경 파일이 없습니다: %s" % path)
		return

	background.texture = load(path) as Texture2D
	background.visible = true


func _next_line() -> void:
	var line: Dictionary = _runner.advance()
	if _runner.is_finished():
		_request_close()
		return

	var speaker: Dictionary = Speakers.get_speaker(line.get("speaker", ""))
	var text: String = line.get("text", "")

	# 중앙 초상은 화면 모드에서만. 내레이션이면 숨김
	if _is_screen:
		var face: Texture2D = speaker.get("portrait", null)
		portrait.visible = face != null
		if face != null:
			portrait.texture = face

	dialogue_box.show_line(speaker, text)


func _request_close() -> void:
	_closing = true
	_do_close.call_deferred()


func _do_close() -> void:
	if _is_screen:
		if ScreenManager.is_transitioning():
			return   # on_entered()가 다시 호출한다
		var target: StringName = _next
		if target == &"":
			push_warning("Dialogue: screen 모드인데 next가 없어 시작 화면으로 이동합니다.")
			target = &"startscreen"
		ScreenManager.show_screen(target)
	else:
		ScreenManager.pop_overlay(self)
		finished.emit()
