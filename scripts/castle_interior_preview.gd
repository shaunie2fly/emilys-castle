extends Node2D

const STAGE_1_SCENE := "res://scenes/levels/stage_1_woods.tscn"

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Emily/Camera2D


func _ready() -> void:
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 480
	camera.limit_bottom = 270
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("castle_hall")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		GameState.start_stage(1, 3)
		SceneTransition.transition_to(STAGE_1_SCENE)
