extends Node2D

const DEMO_STAGE_SCENE := preload("res://scenes/levels/stage_1_woods.tscn")
const START_STAGE_PATH := "res://scenes/levels/stage_1_woods.tscn"
const CHRISTMAS_STAGE_PATH := "res://scenes/levels/stage_christmas.tscn"

const STARTUP_GRACE_SEC := 0.40
const DEMO_LOOP_SEC := 23.5
const DEMO_MAX_X := 1820.0
const LOGO_BASE_Y := 82.0

var _time: float = 0.0
var _startup_timer: float = 0.0
var _demo_elapsed: float = 0.0
var _starting: bool = false
var _looping: bool = false
var _demo_stage: Node2D = null
var _demo_emily: CharacterBody2D = null

@onready var demo_holder: Node2D = $DemoHolder
@onready var demo_fade_rect: ColorRect = $DemoFadeLayer/DemoFadeRect
@onready var logo_group: Node2D = $TitleOverlay/LogoGroup
@onready var logo_sparkles: CPUParticles2D = $TitleOverlay/LogoGroup/LogoSparkles
@onready var start_burst: CPUParticles2D = $TitleOverlay/LogoGroup/StartBurst
@onready var twinkle_stars: Array[Sprite2D] = [
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar1,
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar2,
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar3,
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar4,
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar5,
	$TitleOverlay/LogoGroup/TwinkleStars/TwinkleStar6,
]
@onready var prompt_label: Label = $TitleOverlay/PromptLabel
@onready var holiday_btn: Button = $TitleOverlay/HolidayBtn
@onready var records_label: Label = $TitleOverlay/RecordsLabel


func _ready() -> void:
	get_tree().paused = false
	GameState.is_demo_mode = true
	GameState.has_broom = true
	GameState.magic = GameState.max_magic
	GameState.health = GameState.max_health
	GameState.dialogue_active = false

	demo_fade_rect.color = Color(0.102, 0.051, 0.157, 0.0)
	holiday_btn.pressed.connect(_start_christmas_stage)
	_refresh_records_strip()
	_spawn_demo_stage()

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("title_theme", 0.6)


func _refresh_records_strip() -> void:
	var parts: Array[String] = []
	var labels := [
		["stage_1", "S1"],
		["stage_2", "S2"],
		["stage_christmas", "XMAS"],
	]
	for item in labels:
		var key: String = item[0]
		if not GameState.stage_records.has(key):
			continue
		var rec: Dictionary = GameState.stage_records[key]
		var bt := maxi(0, int(rec.get("best_time", 0.0)))
		var bs := int(rec.get("best_stars", 0))
		var nd := " ND" if bool(rec.get("no_damage_cleared", false)) else ""
		parts.append("%s %02d:%02d (%d★%s)" % [item[1], bt / 60, bt % 60, bs, nd])
	if parts.is_empty():
		records_label.visible = false
	else:
		records_label.text = "BEST  " + "  |  ".join(parts)
		records_label.visible = true


func _process(delta: float) -> void:
	_time += delta
	_startup_timer += delta
	_demo_elapsed += delta

	logo_group.position.y = LOGO_BASE_Y + sin(_time * 1.6) * 2.5

	for i in twinkle_stars.size():
		var star := twinkle_stars[i]
		var phase := float(i) * 1.15
		var pulse := pow(0.5 + 0.5 * sin(_time * 3.1 + phase), 2.0)
		var base_scale := 0.55 + 0.55 * pulse
		star.scale = Vector2(base_scale, base_scale)
		star.rotation = sin(_time * 1.4 + phase) * 0.22
		star.modulate = Color(1.0 + 0.25 * pulse, 0.96 + 0.15 * pulse, 0.85 + 0.15 * pulse, 0.22 + 0.78 * pulse)

	if _starting:
		var fast_on := int(floor(_time / 0.06)) % 2 == 0
		prompt_label.modulate.a = 1.0 if fast_on else 0.15
		return

	var flash_pulse := 0.5 + 0.5 * sin(_time * (TAU / 1.3))
	prompt_label.modulate.a = lerpf(0.28, 1.0, flash_pulse)
	var holiday_pulse := 0.5 + 0.5 * sin(_time * 2.8)
	holiday_btn.modulate = Color(0.76, 0.96, 1.0, 1.0).lerp(Color(1.0, 0.92, 0.48, 1.0), holiday_pulse)

	if not _looping:
		var emily_past_end := is_instance_valid(_demo_emily) and _demo_emily.global_position.x >= DEMO_MAX_X
		if _demo_elapsed >= DEMO_LOOP_SEC or emily_past_end:
			_loop_demo_stage()


func _unhandled_input(event: InputEvent) -> void:
	if _starting or _startup_timer < STARTUP_GRACE_SEC:
		return
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		if event.keycode in [KEY_F8, KEY_F9]:
			return
		if event.keycode == KEY_X:
			_start_christmas_stage()
			get_viewport().set_input_as_handled()
			return
		_start_game()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_Y, JOY_BUTTON_X]:
			_start_christmas_stage()
		else:
			_start_game()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_start_game()
		get_viewport().set_input_as_handled()


func _spawn_demo_stage() -> void:
	for child in demo_holder.get_children():
		child.queue_free()
	_clear_stray_world_children()

	GameState.is_demo_mode = true
	GameState.has_broom = true
	GameState.magic = GameState.max_magic
	GameState.health = GameState.max_health
	GameState.dialogue_active = false

	_demo_elapsed = 0.0
	_demo_stage = DEMO_STAGE_SCENE.instantiate()
	_demo_stage.set("demo_background", true)
	demo_holder.add_child(_demo_stage)
	_demo_emily = _demo_stage.get_node_or_null("Emily")


func _clear_stray_world_children() -> void:
	for child in get_children():
		if child in [demo_holder, $DemoFadeLayer, $TitleOverlay]:
			continue
		child.queue_free()


func _loop_demo_stage() -> void:
	if _looping or _starting:
		return
	_looping = true
	var tw_out := create_tween()
	tw_out.tween_property(demo_fade_rect, "color:a", 1.0, 0.38)
	await tw_out.finished
	if _starting or not is_inside_tree():
		_looping = false
		return
	_spawn_demo_stage()
	await get_tree().process_frame
	if _starting or not is_inside_tree():
		_looping = false
		return
	var tw_in := create_tween()
	tw_in.tween_property(demo_fade_rect, "color:a", 0.0, 0.38)
	await tw_in.finished
	_looping = false


func _start_game() -> void:
	if _starting:
		return
	_starting = true
	GameState.is_demo_mode = false

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("cube_star_dock")

	start_burst.restart()
	await get_tree().create_timer(0.48).timeout
	if not is_inside_tree():
		return

	GameState.reset_new_game()
	SceneTransition.transition_to(START_STAGE_PATH)


func _start_christmas_stage() -> void:
	if _starting:
		return
	_starting = true
	GameState.is_demo_mode = false

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("xmas_chime")

	start_burst.restart()
	await get_tree().create_timer(0.48).timeout
	if not is_inside_tree():
		return

	GameState.reset_new_game()
	SceneTransition.transition_to(CHRISTMAS_STAGE_PATH)
