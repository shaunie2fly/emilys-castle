extends Node2D

const CASTLE_INTERIOR_SCENE := "res://scenes/levels/castle_interior_preview.tscn"
const STAGE_CLEAR_SCENE := preload("res://scenes/ui/stage_clear_overlay.tscn")

@export var require_boss_defeated: bool = false
@export var show_clear_summary: bool = false
@export var stage_display_name: String = "STAGE 2: SKY ISLANDS"
@export var boss_display_name: String = "THE RAINBOW KING ★"
@export var stage_key: String = "stage_2"

var _is_open: bool = false
var _boss_cleared: bool = false
var _transitioning: bool = false
var _elapsed_time: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var doorway_area: Area2D = $DoorwayArea
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "closed",
			"texture_path": "res://art/world/Emilys_Castle_Spritesheet.png",
			"cols": 2,
			"rows": 2,
			"row": 0,
			"frames": [0],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "opening",
			"texture_path": "res://art/world/Emilys_Castle_Spritesheet.png",
			"cols": 2,
			"rows": 2,
			"row": 0,
			"frames": [0, 1],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "open",
			"texture_path": "res://art/world/Emilys_Castle_Spritesheet.png",
			"cols": 2,
			"rows": 2,
			"row": 1,
			"frames": [0],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "restored",
			"texture_path": "res://art/world/Emilys_Castle_Spritesheet.png",
			"cols": 2,
			"rows": 2,
			"row": 1,
			"frames": [1],
			"fps": 4.0,
			"loop": false,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)
	doorway_area.body_entered.connect(_on_doorway_body_entered)
	GameState.cubes_changed.connect(_on_cubes_changed)

	_update_open_state()


func _process(delta: float) -> void:
	if not _transitioning and not GameState.is_demo_mode:
		_elapsed_time += delta


func mark_boss_defeated() -> void:
	_boss_cleared = true
	_update_open_state()


func _on_cubes_changed(_collected: int, _required: int) -> void:
	_update_open_state()


func _update_open_state() -> void:
	var ready := GameState.cubes_collected >= GameState.cubes_required and (not require_boss_defeated or _boss_cleared)
	if ready and not _is_open:
		_open_gate()
	elif not ready and not _is_open:
		sprite.play("closed")
		doorway_area.monitoring = false
		prompt_label.visible = false


func _open_gate() -> void:
	_is_open = true
	sprite.play("opening")
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("gate_open")
	doorway_area.set_deferred("monitoring", true)
	prompt_label.visible = true


func _on_animation_finished() -> void:
	if sprite.animation == "opening":
		sprite.play("open")


func _on_doorway_body_entered(body: Node) -> void:
	if _is_open and not _transitioning and body.name == "Emily":
		_transitioning = true
		_complete_stage(body)


func _complete_stage(emily_node: Node) -> void:
	if emily_node.has_method("play_stage_clear_pose"):
		emily_node.play_stage_clear_pose()
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("stop_music"):
			audio_mgr.stop_music(0.25)
		if audio_mgr.has_method("play_jingle"):
			audio_mgr.play_jingle("jingle_victory", -2.0, -28.0)
	await get_tree().create_timer(2.2 if show_clear_summary else 2.6).timeout
	if not is_inside_tree():
		return
	if show_clear_summary:
		var overlay := STAGE_CLEAR_SCENE.instantiate()
		var parent := get_parent() if get_parent() else get_tree().current_scene
		parent.add_child(overlay)
		overlay.setup(stage_display_name, boss_display_name, _elapsed_time, CASTLE_INTERIOR_SCENE, stage_key)
	else:
		SceneTransition.transition_to(CASTLE_INTERIOR_SCENE)
