extends Node

@onready var screen_layer: Node = $ScreenLayer
@onready var overlay_layer: CanvasLayer = $OverlayLayer
@onready var fade: ColorRect = $TransitionLayer/Fade

func _ready() -> void:
	ScreenManager.register_main(screen_layer, overlay_layer, fade)
	ScreenManager.show_screen(&"startscreen", {}, true)
