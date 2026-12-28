extends Area2D

const CASTLE_TEX := "res://art/world/Castle_Tileset.png"
const RECT_ARCH := Rect2(36, 778, 205, 216)
const STAGE_CLEAR_SCENE := preload("res://scenes/ui/stage_clear_overlay.tscn")

@export var next_scene: String = "res://scenes/levels/stage_2_sky_islands.tscn"
@export var gate_title: String = "Forest Archway"
@export var locked_hint_template: String = "The stone archway is sealed! Shatter %d more Magic Cube(s) in the Whispering Woods to open the path to the Sky Islands."
@export var require_boss_defeated: bool = false
@export var boss_locked_hint: String = "Defeat the Holiday Grinch before the North Pole Archway will open!"
@export var show_clear_summary: bool = false
@export var stage_display_name: String = ""
@export var boss_display_name: String = ""
@export var stage_key: String = ""

var _unlocked: bool = false
var _boss_cleared: bool = false
var _transitioning: bool = false
var _warned_locked: bool = false
var _elapsed_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow_poly: Polygon2D = $PortalGlow
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.texture = SpriteHelper.make_atlas(CASTLE_TEX, RECT_ARCH)
	body_entered.connect(_on_body_entered)
	GameState.cubes_changed.connect(_on_cubes_changed)
	_update_lock_state()


func mark_boss_defeated() -> void:
	_boss_cleared = true
	_warned_locked = false
	_update_lock_state()


func _on_cubes_changed(_collected: int, _required: int) -> void:
	_update_lock_state()


func _update_lock_state() -> void:
	_unlocked = GameState.cubes_collected >= GameState.cubes_required and (not require_boss_defeated or _boss_cleared)
	glow_poly.visible = _unlocked
	prompt_label.visible = _unlocked
	sprite.modulate = Color(1.15, 1.12, 1.0, 1.0) if _unlocked else Color(0.65, 0.65, 0.72, 1.0)


func _on_body_entered(body: Node) -> void:
	if body.name != "Emily" or _transitioning:
		return
	if _unlocked:
		_transitioning = true
		_complete_stage(body)
	elif not _warned_locked and not GameState.dialogue_active:
		_warned_locked = true
		var rem := GameState.cubes_required - GameState.cubes_collected
		if require_boss_defeated and not _boss_cleared:
			GameState.request_dialogue(gate_title, [boss_locked_hint])
		else:
			GameState.request_dialogue(gate_title, [locked_hint_template % rem])


func _process(delta: float) -> void:
	if not _transitioning and not GameState.is_demo_mode:
		_elapsed_time += delta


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
		var label := stage_display_name if not stage_display_name.is_empty() else gate_title.to_upper()
		overlay.setup(label, boss_display_name, _elapsed_time, next_scene, stage_key)
	else:
		SceneTransition.transition_to(next_scene)
