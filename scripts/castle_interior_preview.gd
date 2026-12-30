extends Node2D

const STAGE_1_SCENE := "res://scenes/levels/stage_1_woods.tscn"
const CHRISTMAS_SCENE := "res://scenes/levels/stage_christmas.tscn"
const TITLE_SCREEN_SCENE := "res://scenes/ui/title_screen.tscn"
const FIREWORK_INTERVAL := 1.15
const FIREWORK_COLORS: Array[Color] = [
	Color(1.0, 0.90, 0.34, 1.0),
	Color(1.0, 0.56, 0.86, 1.0),
	Color(0.56, 0.94, 1.0, 1.0),
	Color(0.82, 0.68, 1.0, 1.0),
]

var _celebrating: bool = false
var _firework_timer: float = 0.0
var _leaving: bool = false

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Emily/Camera2D
@onready var star_tree: Area2D = $CastleStarTree
@onready var royal_backdrop: ColorRect = $RoyalBackdrop
@onready var banner_label: Label = $PreviewBanner/BannerLabel


func _ready() -> void:
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	star_tree.star_restored.connect(_on_star_restored)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 480
	camera.limit_bottom = 270
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("castle_hall")


func _process(delta: float) -> void:
	if not _celebrating:
		return
	_firework_timer -= delta
	if _firework_timer <= 0.0:
		_firework_timer = FIREWORK_INTERVAL
		_spawn_firework_burst(Vector2(randf_range(90.0, 410.0), randf_range(44.0, 118.0)))


func _on_star_restored() -> void:
	if _celebrating:
		return
	_celebrating = true
	_firework_timer = 0.65
	var bg_tw := create_tween()
	bg_tw.tween_property(royal_backdrop, "color", Color(0.22, 0.16, 0.34, 1.0), 0.8)
	if emily != null and emily.has_method("play_stage_clear_pose"):
		emily.play_stage_clear_pose()
	if hud != null and hud.has_method("show_stage_banner"):
		hud.show_stage_banner("★ EMILY'S CASTLE RESTORED! ★")
	banner_label.text = "★ EMILY'S CASTLE RESTORED! ★  [Space/T] Title  ·  [X] Snow Village  ·  [R] Stage 1"
	_spawn_firework_burst(star_tree.global_position + Vector2(-46.0, -52.0))
	_spawn_firework_burst(star_tree.global_position + Vector2(46.0, -64.0))
	_spawn_firework_burst(star_tree.global_position + Vector2(0.0, -78.0))


func _spawn_firework_burst(pos: Vector2) -> void:
	var burst := CPUParticles2D.new()
	burst.z_index = 6
	burst.global_position = pos
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 22
	burst.lifetime = 0.85
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 38.0)
	burst.initial_velocity_min = 24.0
	burst.initial_velocity_max = 68.0
	burst.scale_amount_min = 1.4
	burst.scale_amount_max = 2.8
	burst.color = FIREWORK_COLORS[randi() % FIREWORK_COLORS.size()]
	burst.tree_entered.connect(func() -> void:
		burst.emitting = true
		var tw := burst.create_tween()
		tw.tween_interval(0.95)
		tw.tween_callback(burst.queue_free)
	, CONNECT_ONE_SHOT)
	call_deferred("add_child", burst)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_leaving = true
		get_viewport().set_input_as_handled()
		GameState.start_stage(1, 3)
		SceneTransition.transition_to(STAGE_1_SCENE)
		return
	if not _celebrating or GameState.dialogue_active:
		return
	var go_title := false
	var go_xmas := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_T, KEY_SPACE]:
			go_title = true
		elif event.keycode == KEY_X:
			go_xmas = true
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
			go_title = true
		elif event.button_index in [JOY_BUTTON_X, JOY_BUTTON_Y]:
			go_xmas = true
	if go_title or go_xmas:
		_leaving = true
		get_viewport().set_input_as_handled()
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("play_ui"):
			audio_mgr.play_ui("ui_confirm")
		SceneTransition.transition_to(CHRISTMAS_SCENE if go_xmas else TITLE_SCREEN_SCENE)
