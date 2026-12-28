extends Node2D

const GoldenStarScript := preload("res://scripts/golden_star.gd")
const FREED_CUBE_SHEET := "res://art/items/Freed_Cube_Star_Spritesheet.png"

const POP_DURATION := 0.13
const FLY_DURATION_MIN := 0.42
const FLY_DURATION_MAX := 0.50
const ACCEL_EXPONENT := 2.8

const CUBE_BLOOM_DURATION := 0.45
const CUBE_ANTICIPATION_DURATION := 0.12
const CUBE_FLY_DURATION := 0.65
const CUBE_ACCEL_EXPONENT := 3.2

const BASE_SCALE := Vector2(0.14, 0.14)
const CUBE_BASE_SCALE := Vector2(0.16, 0.16)
const TAIL_ANGLE_OFFSET := PI / 4.0

enum Phase { IDLE, POP, CUBE_BLOOM, CUBE_ANTICIPATION, FLY, BURST, FINISHED }

var is_cube_star: bool = false

var _phase: Phase = Phase.IDLE
var _phase_time: float = 0.0
var _fly_duration: float = 0.46
var _accel_exp: float = ACCEL_EXPONENT
var _active_base_scale: Vector2 = BASE_SCALE
var _scale_start: float = 1.15
var _scale_end: float = 0.85
var _burst_scale: float = 1.25
var _ribbon_phase: float = 0.0

var _start_pos: Vector2 = Vector2.ZERO
var _arc_end: Vector2 = Vector2.ZERO
var _pullback_start: Vector2 = Vector2.ZERO
var _pullback_end: Vector2 = Vector2.ZERO
var _p0: Vector2 = Vector2.ZERO
var _p1: Vector2 = Vector2.ZERO
var _last_target_pos: Vector2 = Vector2.ZERO
var _target_node: Control = null
var _on_arrived: Callable = Callable()

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var bloom_flash: Polygon2D = $BloomFlash
@onready var ribbon_gold: Line2D = $RibbonGold
@onready var ribbon_white: Line2D = $RibbonWhite
@onready var trail_sparkles: CPUParticles2D = $TrailSparkles


static func build_cube_star_sprite_frames() -> SpriteFrames:
	return SpriteHelper.build_sprite_frames([
		{
			"name": "release_bloom",
			"texture_path": FREED_CUBE_SHEET,
			"cols": 4,
			"rows": 4,
			"indices": [0, 1, 2, 3],
			"fps": 12.0,
			"loop": false,
		},
		{
			"name": "orbital_spin",
			"texture_path": FREED_CUBE_SHEET,
			"cols": 4,
			"rows": 4,
			"indices": [4, 5, 6, 7],
			"fps": 10.0,
			"loop": true,
		},
		{
			"name": "braided_flight",
			"texture_path": FREED_CUBE_SHEET,
			"cols": 4,
			"rows": 4,
			"indices": [8, 9, 10, 11],
			"fps": 13.0,
			"loop": true,
		},
		{
			"name": "arrival_cross_flare",
			"texture_path": FREED_CUBE_SHEET,
			"cols": 4,
			"rows": 4,
			"indices": [12, 13, 14, 15],
			"fps": 14.0,
			"loop": false,
		},
	])


func _ready() -> void:
	sprite.sprite_frames = GoldenStarScript.build_star_sprite_frames()
	sprite.animation_finished.connect(_on_animation_finished)


func launch(start_pos: Vector2, target_node: Control, on_arrived: Callable) -> void:
	is_cube_star = false
	_active_base_scale = BASE_SCALE
	_accel_exp = ACCEL_EXPONENT
	_scale_start = 1.15
	_scale_end = 0.85
	_burst_scale = 1.25
	sprite.sprite_frames = GoldenStarScript.build_star_sprite_frames()
	sprite.self_modulate = Color.WHITE
	bloom_flash.visible = false
	ribbon_gold.visible = false
	ribbon_white.visible = false

	_start_pos = start_pos
	_arc_end = start_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-24.0, -12.0))
	_target_node = target_node
	_on_arrived = on_arrived
	_last_target_pos = _get_target_center()
	_fly_duration = randf_range(FLY_DURATION_MIN, FLY_DURATION_MAX)
	_phase = Phase.POP
	_phase_time = 0.0

	position = _start_pos
	sprite.rotation = 0.0
	sprite.scale = _active_base_scale * 0.9
	sprite.visible = true
	sprite.play("pickup_pop")
	trail_sparkles.emitting = false


func launch_cube_star(start_pos: Vector2, target_node: Control, on_arrived: Callable) -> void:
	is_cube_star = true
	_active_base_scale = CUBE_BASE_SCALE
	_accel_exp = CUBE_ACCEL_EXPONENT
	_scale_start = 1.45
	_scale_end = 1.10
	_burst_scale = 1.55
	_ribbon_phase = 0.0
	sprite.sprite_frames = build_cube_star_sprite_frames()
	sprite.self_modulate = Color(1.18, 1.12, 1.0, 1.0)
	_configure_cube_trail_particles()
	_configure_braided_ribbons()

	_start_pos = start_pos
	_arc_end = start_pos + Vector2(0.0, -32.0)
	_target_node = target_node
	_on_arrived = on_arrived
	_last_target_pos = _get_target_center()
	_fly_duration = CUBE_FLY_DURATION
	_phase = Phase.CUBE_BLOOM
	_phase_time = 0.0

	position = _start_pos
	sprite.rotation = 0.0
	sprite.scale = _active_base_scale * 0.5
	sprite.visible = true
	sprite.play("release_bloom")

	bloom_flash.visible = true
	bloom_flash.rotation = 0.0
	bloom_flash.scale = Vector2(0.6, 0.6)
	bloom_flash.modulate = Color(1.0, 0.95, 0.65, 0.85)
	trail_sparkles.emitting = true
	_play_sfx("cube_star_release")


func _configure_cube_trail_particles() -> void:
	trail_sparkles.amount = 24
	trail_sparkles.lifetime = 0.42
	trail_sparkles.emission_sphere_radius = 6.0
	trail_sparkles.initial_velocity_min = 10.0
	trail_sparkles.initial_velocity_max = 26.0
	trail_sparkles.scale_amount_min = 1.2
	trail_sparkles.scale_amount_max = 2.4
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.55, 1.0),
		Color(1.0, 1.0, 1.0, 0.95),
		Color(0.65, 0.94, 1.0, 0.8),
		Color(1.0, 0.72, 0.92, 0.6),
		Color(0.82, 0.74, 1.0, 0.0),
	])
	trail_sparkles.color_ramp = grad


func _configure_braided_ribbons() -> void:
	var gold_grad := Gradient.new()
	gold_grad.colors = PackedColorArray([Color(1.0, 0.78, 0.2, 0.0), Color(1.0, 0.88, 0.35, 0.75), Color(1.0, 0.96, 0.72, 0.95)])
	gold_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ribbon_gold.gradient = gold_grad
	ribbon_gold.clear_points()
	ribbon_gold.visible = false

	var white_grad := Gradient.new()
	white_grad.colors = PackedColorArray([Color(0.75, 0.95, 1.0, 0.0), Color(1.0, 0.82, 0.95, 0.65), Color(1.0, 1.0, 1.0, 0.9)])
	white_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ribbon_white.gradient = white_grad
	ribbon_white.clear_points()
	ribbon_white.visible = false


func _process(delta: float) -> void:
	match _phase:
		Phase.POP:
			_phase_time += delta
			var t := clampf(_phase_time / POP_DURATION, 0.0, 1.0)
			var ease_out := 1.0 - pow(1.0 - t, 2.0)
			position = _start_pos.lerp(_arc_end, ease_out)
			sprite.scale = _active_base_scale * lerpf(0.9, 1.35, ease_out)
			if t >= 1.0:
				_begin_fly()

		Phase.CUBE_BLOOM:
			_phase_time += delta
			var t := clampf(_phase_time / CUBE_BLOOM_DURATION, 0.0, 1.0)
			var ease_out := 1.0 - pow(1.0 - t, 3.0)
			position = _start_pos.lerp(_arc_end, ease_out) + Vector2(0.0, sin(_phase_time * 12.0) * 1.4)
			sprite.scale = _active_base_scale * lerpf(0.5, 1.45, ease_out)
			bloom_flash.rotation += delta * 5.0
			bloom_flash.scale = Vector2.ONE * lerpf(0.7, 1.35, ease_out)
			bloom_flash.modulate.a = (1.0 - t) * 0.85
			if _phase_time >= CUBE_BLOOM_DURATION:
				_begin_cube_anticipation()

		Phase.CUBE_ANTICIPATION:
			_phase_time += delta
			var t := clampf(_phase_time / CUBE_ANTICIPATION_DURATION, 0.0, 1.0)
			var ease_t := sin(t * PI * 0.5)
			position = _pullback_start.lerp(_pullback_end, ease_t)
			sprite.scale = _active_base_scale * lerpf(1.45, 1.32, t)
			if t >= 1.0:
				_begin_fly()

		Phase.FLY:
			_phase_time += delta
			_last_target_pos = _get_target_center()
			var t := clampf(_phase_time / _fly_duration, 0.0, 1.0)
			var u := pow(t, _accel_exp)
			var inv := 1.0 - u
			var next_pos := (inv * inv) * _p0 + (2.0 * inv * u) * _p1 + (u * u) * _last_target_pos
			var tangent := next_pos - position
			position = next_pos
			if tangent.length_squared() > 0.0001:
				sprite.rotation = tangent.angle() + TAIL_ANGLE_OFFSET
				if is_cube_star:
					_ribbon_phase += delta * 28.0
					var perp := Vector2(-tangent.y, tangent.x).normalized()
					var amp := 4.5 * (1.0 - t * 0.45)
					var wave := sin(_ribbon_phase) * amp
					ribbon_gold.add_point(position + perp * wave)
					ribbon_white.add_point(position - perp * wave)
					if ribbon_gold.get_point_count() > 14:
						ribbon_gold.remove_point(0)
					if ribbon_white.get_point_count() > 14:
						ribbon_white.remove_point(0)
			sprite.scale = _active_base_scale * lerpf(_scale_start, _scale_end, u)
			if t >= 1.0:
				_arrive_at_hud()


func _begin_cube_anticipation() -> void:
	_phase = Phase.CUBE_ANTICIPATION
	_phase_time = 0.0
	bloom_flash.visible = false
	_pullback_start = position
	_last_target_pos = _get_target_center()
	var away := (_pullback_start - _last_target_pos).normalized()
	if away.length_squared() < 0.01:
		away = Vector2(-0.7, 0.7)
	_pullback_end = _pullback_start + away * 10.0 + Vector2(0.0, 4.0)
	sprite.play("braided_flight")


func _begin_fly() -> void:
	_phase = Phase.FLY
	_phase_time = 0.0
	_p0 = position
	_last_target_pos = _get_target_center()
	var mid := (_p0 + _last_target_pos) * 0.5
	var delta_vec := _last_target_pos - _p0
	var perp := Vector2(-delta_vec.y, delta_vec.x).normalized()
	if perp.length_squared() < 0.01:
		perp = Vector2(0.0, 1.0)
	if is_cube_star:
		var side_sign := -1.0 if perp.x < 0.0 else 1.0
		_p1 = mid + perp * (side_sign * 46.0) + Vector2(-28.0, 54.0)
		ribbon_gold.clear_points()
		ribbon_white.clear_points()
		ribbon_gold.add_point(position)
		ribbon_white.add_point(position)
		ribbon_gold.visible = true
		ribbon_white.visible = true
		sprite.play("braided_flight")
		_play_sfx("cube_star_fly")
	else:
		var swing := randf_range(-34.0, 48.0)
		var sag := randf_range(16.0, 52.0)
		_p1 = mid + perp * swing + Vector2(0.0, sag)
		sprite.play("fly_trail")
	trail_sparkles.emitting = true


func _arrive_at_hud() -> void:
	_phase = Phase.BURST
	trail_sparkles.emitting = false
	bloom_flash.visible = false
	ribbon_gold.visible = false
	ribbon_white.visible = false
	ribbon_gold.clear_points()
	ribbon_white.clear_points()
	sprite.rotation = 0.0
	position = _last_target_pos
	sprite.scale = _active_base_scale * _burst_scale
	if _on_arrived.is_valid():
		_on_arrived.call()
	sprite.play("arrival_cross_flare" if is_cube_star else "hud_burst")


func _get_target_center() -> Vector2:
	if is_instance_valid(_target_node):
		return _target_node.get_global_rect().get_center()
	return _last_target_pos


func _on_animation_finished() -> void:
	if _phase == Phase.CUBE_BLOOM and sprite.animation == "release_bloom":
		sprite.play("orbital_spin")
	elif _phase == Phase.BURST and sprite.animation in ["hud_burst", "arrival_cross_flare"]:
		_phase = Phase.FINISHED
		sprite.visible = false
		get_tree().create_timer(0.40 if is_cube_star else 0.35).timeout.connect(queue_free)


func _play_sfx(sfx_name: String) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name)
