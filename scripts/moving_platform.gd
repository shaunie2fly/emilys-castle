@tool
extends AnimatableBody2D

enum MovementMode { VERTICAL, HORIZONTAL, CUSTOM_OFFSET, CIRCULAR }
enum TriggerMode { ALWAYS_ACTIVE, RIDE_TRIGGERED, WAND_ACTIVATED }
enum ThemeStyle { FOREST_GRASS, WOOD_BRIDGE, CASTLE_STONE, CASTLE_BRIDGE, WINTER_SNOW, CANDY_BRIDGE }

const TILE_W := 24.0
const ARRIVE_SFX_RADIUS := 260.0
const GROUND_TEX_PATH := "res://art/world/ground_tiles_24.png"
const CASTLE_TEX_PATH := "res://art/world/castle_tiles_24.png"
const WINTER_TEX_PATH := "res://art/world/winter_tiles_24.png"
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")

const THEME_CONFIG := {
	ThemeStyle.FOREST_GRASS: {
		"tex": GROUND_TEX_PATH,
		"left": Rect2(0, 72, 24, 24),
		"mid": Rect2(24, 72, 24, 24),
		"right": Rect2(48, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 12.0,
	},
	ThemeStyle.WOOD_BRIDGE: {
		"tex": GROUND_TEX_PATH,
		"left": Rect2(72, 72, 24, 24),
		"mid": Rect2(96, 72, 24, 24),
		"right": Rect2(120, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 12.0,
	},
	ThemeStyle.CASTLE_STONE: {
		"tex": CASTLE_TEX_PATH,
		"left": Rect2(0, 72, 24, 24),
		"mid": Rect2(24, 72, 24, 24),
		"right": Rect2(48, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 14.0,
	},
	ThemeStyle.CASTLE_BRIDGE: {
		"tex": CASTLE_TEX_PATH,
		"left": Rect2(72, 72, 24, 24),
		"mid": Rect2(96, 72, 24, 24),
		"right": Rect2(120, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 10.0,
	},
	ThemeStyle.WINTER_SNOW: {
		"tex": WINTER_TEX_PATH,
		"left": Rect2(0, 72, 24, 24),
		"mid": Rect2(24, 72, 24, 24),
		"right": Rect2(48, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 12.0,
	},
	ThemeStyle.CANDY_BRIDGE: {
		"tex": WINTER_TEX_PATH,
		"left": Rect2(72, 72, 24, 24),
		"mid": Rect2(96, 72, 24, 24),
		"right": Rect2(120, 72, 24, 24),
		"vis_h": 24.0,
		"col_h": 10.0,
	},
}

enum _RideState { IDLE, GOING, WAITING_AT_END, RETURNING }
enum _WandState { SLEEPING, ACTIVE_CONTINUOUS, ROUND_TRIP_GOING, ROUND_TRIP_PAUSE, ROUND_TRIP_BACK }

@export var movement_mode: MovementMode = MovementMode.VERTICAL:
	set(value):
		movement_mode = value
		if is_node_ready():
			queue_redraw()

@export var travel_distance: float = -72.0:
	set(value):
		travel_distance = value
		if is_node_ready():
			queue_redraw()

@export var custom_offset: Vector2 = Vector2(72.0, -48.0):
	set(value):
		custom_offset = value
		if is_node_ready():
			queue_redraw()

@export var orbit_radius: Vector2 = Vector2(48.0, 28.0):
	set(value):
		orbit_radius = value
		if is_node_ready():
			queue_redraw()

@export var speed: float = 44.0
@export var endpoint_pause: float = 0.45
@export var use_smooth_easing: bool = true
@export_range(0.0, 1.0, 0.01) var phase_offset: float = 0.0

@export var trigger_mode: TriggerMode = TriggerMode.ALWAYS_ACTIVE:
	set(value):
		trigger_mode = value
		if is_node_ready():
			_rebuild_platform()

@export var wand_stays_active: bool = true

@export var theme_style: ThemeStyle = ThemeStyle.FOREST_GRASS:
	set(value):
		theme_style = value
		if is_node_ready():
			_rebuild_platform()
			queue_redraw()

@export var width_tiles: int = 3:
	set(value):
		width_tiles = maxi(1, value)
		if is_node_ready():
			_rebuild_platform()
			queue_redraw()

@export var one_way_collision: bool = true:
	set(value):
		one_way_collision = value
		if is_node_ready():
			_rebuild_platform()

@export var show_guide_track: bool = true:
	set(value):
		show_guide_track = value
		if is_node_ready():
			queue_redraw()

var _start_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _progress: float = 0.0
var _hold_timer: float = 0.0
var _last_phase_leg: int = -1
var _rider: Node2D = null
var _ride_state: _RideState = _RideState.IDLE
var _wand_state: _WandState = _WandState.SLEEPING
var _wand_awake: bool = false
var _col_height: float = 12.0

@onready var tile_container: Node2D = $TileContainer
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var rider_detector: Area2D = $RiderDetector
@onready var rider_shape: CollisionShape2D = $RiderDetector/CollisionShape2D
@onready var wand_hitbox: Area2D = $WandHitbox
@onready var wand_shape: CollisionShape2D = $WandHitbox/CollisionShape2D
@onready var ambient_sparkles: CPUParticles2D = $AmbientSparkles
@onready var wand_rune: Polygon2D = $WandRune


func _ready() -> void:
	sync_to_physics = true
	_rebuild_platform()
	if Engine.is_editor_hint():
		queue_redraw()
		return

	add_to_group("moving_platforms")
	_start_pos = global_position
	rider_detector.body_entered.connect(_on_rider_entered)
	rider_detector.body_exited.connect(_on_rider_exited)

	if trigger_mode == TriggerMode.ALWAYS_ACTIVE:
		_elapsed = phase_offset * _get_cycle_duration()
		var sample := _sample_cycle(_elapsed)
		_last_phase_leg = int(sample["leg"])
		global_position = sample["pos"]
	else:
		_progress = 0.0
		global_position = _start_pos
	queue_redraw()


func _rebuild_platform() -> void:
	if not is_node_ready():
		return
	var cfg: Dictionary = THEME_CONFIG.get(theme_style, THEME_CONFIG[ThemeStyle.FOREST_GRASS])
	var tex: Texture2D = load(String(cfg["tex"]))
	var vis_h := float(cfg["vis_h"])
	_col_height = float(cfg["col_h"])
	var total_w := float(width_tiles) * TILE_W

	for child in tile_container.get_children():
		child.queue_free()

	for i in width_tiles:
		var rect: Rect2 = cfg["mid"]
		if width_tiles >= 2:
			if i == 0:
				rect = cfg["left"]
			elif i == width_tiles - 1:
				rect = cfg["right"]

		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = rect

		var spr := Sprite2D.new()
		spr.texture = atlas
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = false
		spr.position = Vector2(-total_w * 0.5 + float(i) * TILE_W, 0.0)
		spr.scale = Vector2(TILE_W / rect.size.x, vis_h / rect.size.y)
		tile_container.add_child(spr)

	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(total_w, _col_height)
	collision_shape.shape = body_rect
	collision_shape.position = Vector2(0.0, _col_height * 0.5)
	collision_shape.one_way_collision = one_way_collision

	var det_rect := RectangleShape2D.new()
	det_rect.size = Vector2(maxf(8.0, total_w - 4.0), 8.0)
	rider_shape.shape = det_rect
	rider_shape.position = Vector2(0.0, -4.0)

	var wand_rect := RectangleShape2D.new()
	wand_rect.size = Vector2(total_w + 4.0, _col_height + 6.0)
	wand_shape.shape = wand_rect
	wand_shape.position = Vector2(0.0, _col_height * 0.5)
	wand_hitbox.monitorable = (trigger_mode == TriggerMode.WAND_ACTIVATED) and (Engine.is_editor_hint() or not _wand_awake)

	ambient_sparkles.position = Vector2(0.0, _col_height * 0.65)
	ambient_sparkles.emission_rect_extents = Vector2(total_w * 0.45, 2.0)

	wand_rune.visible = (trigger_mode == TriggerMode.WAND_ACTIVATED)
	wand_rune.position = Vector2(0.0, _col_height * 0.5)
	_refresh_visual_state()


func _refresh_visual_state() -> void:
	if Engine.is_editor_hint():
		tile_container.modulate = Color(0.82, 0.87, 0.96, 1.0) if trigger_mode == TriggerMode.WAND_ACTIVATED else Color.WHITE
		wand_rune.color = Color(0.6, 0.78, 1.0, 0.85)
		ambient_sparkles.emitting = false
		return

	var is_active_glow := true
	if trigger_mode == TriggerMode.WAND_ACTIVATED and not _wand_awake:
		is_active_glow = false
	tile_container.modulate = Color.WHITE if is_active_glow else Color(0.76, 0.82, 0.94, 1.0)
	wand_rune.color = Color(1.0, 0.94, 0.42, 1.0) if _wand_awake else Color(0.55, 0.72, 1.0, 0.75)
	ambient_sparkles.emitting = is_active_glow


func _get_relative_offset() -> Vector2:
	match movement_mode:
		MovementMode.VERTICAL:
			return Vector2(0.0, travel_distance)
		MovementMode.HORIZONTAL:
			return Vector2(travel_distance, 0.0)
		MovementMode.CUSTOM_OFFSET:
			return custom_offset
		_:
			return Vector2.ZERO


func _get_travel_duration() -> float:
	var spd := maxf(4.0, speed)
	if movement_mode == MovementMode.CIRCULAR:
		var avg_r := (absf(orbit_radius.x) + absf(orbit_radius.y)) * 0.5
		var circ := maxf(16.0, TAU * avg_r)
		return circ / spd
	var dist := maxf(8.0, _get_relative_offset().length())
	return dist / spd


func _get_cycle_duration() -> float:
	if movement_mode == MovementMode.CIRCULAR:
		return _get_travel_duration()
	var t_move := _get_travel_duration()
	var t_pause := maxf(0.0, endpoint_pause)
	return (t_move + t_pause) * 2.0


func _ease_factor(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 0.5 - 0.5 * cos(c * PI) if use_smooth_easing else c


func _eval_segment_pos(p: float) -> Vector2:
	if movement_mode == MovementMode.CIRCULAR:
		var angle := p * TAU
		return _start_pos + Vector2(cos(angle) * orbit_radius.x, sin(angle) * orbit_radius.y)
	return _start_pos + _get_relative_offset() * _ease_factor(p)


func _sample_cycle(elapsed_sec: float) -> Dictionary:
	if movement_mode == MovementMode.CIRCULAR:
		var dur := _get_travel_duration()
		var cyc := fposmod(elapsed_sec / dur, 1.0)
		var angle := cyc * TAU
		var p := _start_pos + Vector2(cos(angle) * orbit_radius.x, sin(angle) * orbit_radius.y)
		return {"pos": p, "leg": 0}

	var t_move := _get_travel_duration()
	var t_pause := maxf(0.0, endpoint_pause)
	var half := t_move + t_pause
	var cyc_time := fposmod(elapsed_sec, half * 2.0)

	if cyc_time < t_move:
		return {"pos": _eval_segment_pos(cyc_time / t_move), "leg": 0}
	elif cyc_time < half:
		return {"pos": _start_pos + _get_relative_offset(), "leg": 1}
	elif cyc_time < half + t_move:
		var back_t := 1.0 - (cyc_time - half) / t_move
		return {"pos": _eval_segment_pos(back_t), "leg": 2}
	else:
		return {"pos": _start_pos, "leg": 3}


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var prev_pos := global_position
	var target_pos := global_position

	match trigger_mode:
		TriggerMode.ALWAYS_ACTIVE:
			_elapsed += delta
			var sample := _sample_cycle(_elapsed)
			target_pos = sample["pos"]
			var leg := int(sample["leg"])
			if leg != _last_phase_leg and (leg == 1 or leg == 3):
				_play_arrive_sfx_if_near()
			_last_phase_leg = leg

		TriggerMode.RIDE_TRIGGERED:
			target_pos = _step_ride_triggered(delta)

		TriggerMode.WAND_ACTIVATED:
			target_pos = _step_wand_activated(delta)

	global_position = target_pos
	if show_guide_track and target_pos.distance_squared_to(prev_pos) > 0.0001:
		queue_redraw()


func has_rider(body: Node) -> bool:
	return _rider == body or (rider_detector != null and rider_detector.overlaps_body(body))


func _has_active_rider() -> bool:
	return _rider != null and is_instance_valid(_rider) and not bool(_rider.get("is_flying"))


func _step_ride_triggered(delta: float) -> Vector2:
	var t_move := _get_travel_duration()
	match _ride_state:
		_RideState.IDLE:
			_progress = 0.0
			if _has_active_rider():
				_ride_state = _RideState.GOING
				_play_activate_feedback(false)

		_RideState.GOING:
			_progress += delta / t_move
			if _progress >= 1.0:
				_progress = 1.0
				_ride_state = _RideState.WAITING_AT_END
				_hold_timer = maxf(0.15, endpoint_pause)
				_play_arrive_sfx_if_near()

		_RideState.WAITING_AT_END:
			if _hold_timer > 0.0:
				_hold_timer = maxf(0.0, _hold_timer - delta)
			if _hold_timer <= 0.0 and not _has_active_rider():
				_ride_state = _RideState.RETURNING

		_RideState.RETURNING:
			if _has_active_rider():
				_ride_state = _RideState.GOING
				_play_activate_feedback(false)
			else:
				_progress -= delta / t_move
				if _progress <= 0.0:
					_progress = 0.0
					_ride_state = _RideState.IDLE
					_play_arrive_sfx_if_near()

	return _eval_segment_pos(_progress)


func _step_wand_activated(delta: float) -> Vector2:
	var t_move := _get_travel_duration()
	match _wand_state:
		_WandState.SLEEPING:
			return _start_pos

		_WandState.ACTIVE_CONTINUOUS:
			_elapsed += delta
			var sample := _sample_cycle(_elapsed)
			var leg := int(sample["leg"])
			if leg != _last_phase_leg and (leg == 1 or leg == 3):
				_play_arrive_sfx_if_near()
			_last_phase_leg = leg
			return sample["pos"]

		_WandState.ROUND_TRIP_GOING:
			_progress += delta / t_move
			if _progress >= 1.0:
				_progress = 1.0
				_wand_state = _WandState.ROUND_TRIP_PAUSE
				_hold_timer = maxf(0.2, endpoint_pause)
				_play_arrive_sfx_if_near()
			return _eval_segment_pos(_progress)

		_WandState.ROUND_TRIP_PAUSE:
			_hold_timer -= delta
			if _hold_timer <= 0.0:
				_wand_state = _WandState.ROUND_TRIP_BACK
			return _eval_segment_pos(1.0)

		_WandState.ROUND_TRIP_BACK:
			_progress -= delta / t_move
			if _progress <= 0.0:
				_progress = 0.0
				_wand_state = _WandState.SLEEPING
				_wand_awake = false
				_refresh_visual_state()
				wand_hitbox.set_deferred("monitorable", true)
				_play_arrive_sfx_if_near()
				return _start_pos
			return _eval_segment_pos(_progress)

	return _start_pos


func activate_by_wand() -> bool:
	if trigger_mode != TriggerMode.WAND_ACTIVATED or _wand_awake:
		return false
	_wand_awake = true
	_elapsed = 0.0
	_progress = 0.0
	_last_phase_leg = -1
	_wand_state = _WandState.ACTIVE_CONTINUOUS if wand_stays_active else _WandState.ROUND_TRIP_GOING
	wand_hitbox.set_deferred("monitorable", false)
	_refresh_visual_state()
	_play_activate_feedback(true)
	GameState.rumble(0.25, 0.40, 0.08)
	return true


func _play_activate_feedback(pop_rune: bool) -> void:
	_play_sfx("platform_activate", 0.05, -2.0)
	_spawn_sparkle_burst()
	if pop_rune and wand_rune.visible:
		wand_rune.scale = Vector2(1.9, 1.9)
		var tw := create_tween()
		tw.tween_property(wand_rune, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tile_container.modulate = Color(1.35, 1.3, 1.05, 1.0)
	var ftw := create_tween()
	ftw.tween_property(tile_container, "modulate", Color.WHITE, 0.22)


func _spawn_sparkle_burst() -> void:
	var scene := get_tree().current_scene
	var parent: Node = scene if scene != null else get_parent()
	if parent == null:
		return
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = global_position + Vector2(0.0, _col_height * 0.5)
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", "broom_sparkles", false, 0.14)


func _play_arrive_sfx_if_near() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		var emily := scene.find_child("Emily", true, false) as Node2D
		if emily != null and emily.global_position.distance_to(global_position) > ARRIVE_SFX_RADIUS:
			return
	_play_sfx("platform_arrive", 0.04, 0.0)


func _play_sfx(sfx_id: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_id, pitch_jitter, volume_db, 1.0)


func _on_rider_entered(body: Node) -> void:
	if body.name == "Emily":
		_rider = body as Node2D


func _on_rider_exited(body: Node) -> void:
	if body == _rider:
		_rider = null


func _draw() -> void:
	if not show_guide_track:
		return
	var base := Vector2.ZERO if Engine.is_editor_hint() else (_start_pos - global_position)
	var center_offset := Vector2(0.0, _col_height * 0.5)
	var p0 := base + center_offset

	if movement_mode == MovementMode.CIRCULAR:
		var steps := 24
		for i in steps:
			var a := (float(i) / float(steps)) * TAU
			var pt := p0 + Vector2(cos(a) * orbit_radius.x, sin(a) * orbit_radius.y)
			draw_rect(Rect2(pt - Vector2.ONE, Vector2(2.0, 2.0)), Color(1.0, 0.95, 0.8, 0.30))
		return

	var rel := _get_relative_offset()
	var dist := rel.length()
	if dist < 2.0:
		return
	var p1 := p0 + rel
	var step_count := maxi(2, int(dist / 8.0))
	for i in range(1, step_count):
		var frac := float(i) / float(step_count)
		var dot_pos := p0.lerp(p1, frac)
		draw_rect(Rect2(dot_pos - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(1.0, 0.96, 0.85, 0.28))

	draw_circle(p0, 2.5, Color(1.0, 0.92, 0.55, 0.45))
	draw_circle(p1, 2.5, Color(1.0, 0.92, 0.55, 0.45))
