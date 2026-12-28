extends Node2D

@export var demo_background: bool = false

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Emily/Camera2D


func _ready() -> void:
	camera.limit_left = 0
	camera.limit_top = -120
	camera.limit_right = 3120
	camera.limit_bottom = 270

	if demo_background:
		emily.demo_mode = true
		if is_instance_valid(hud):
			hud.queue_free()
		return

	GameState.is_demo_mode = false
	GameState.start_stage(1, 3)
	GameState.cubes_changed.connect(_on_cubes_changed)
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	hud.show_stage_banner("★ STAGE 1: WHISPERING WOODS ★")

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("whispering_woods")


func _on_cubes_changed(collected: int, required: int) -> void:
	if collected > 0 and collected < required:
		hud.show_toast("Magic Cube shattered! (%d / %d)" % [collected, required])
