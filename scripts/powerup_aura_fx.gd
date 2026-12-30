extends Node2D

const BASE_POS_Y := -5.0
const RUSH_COLORS: Array[Color] = [
	Color(1.0, 0.92, 0.42, 1.0),
	Color(1.0, 0.56, 0.88, 1.0),
	Color(0.56, 0.96, 1.0, 1.0),
	Color(1.0, 0.96, 0.78, 1.0),
]
const MAGNET_COLORS: Array[Color] = [
	Color(1.0, 0.84, 0.22, 1.0),
	Color(1.0, 0.96, 0.58, 1.0),
	Color(1.0, 0.70, 0.14, 1.0),
	Color(1.0, 0.92, 0.44, 1.0),
]
const ORBIT_SPEEDS_RUSH: Array[float] = [3.6, -3.2, 4.1, -3.5]
const ORBIT_SPEEDS_MAGNET: Array[float] = [2.0, -1.7, 2.3, -1.9]

var _mode: int = 0
var _time: float = 0.0
var _fading_out: bool = false
var _spawn_scale: Vector2 = Vector2.ONE
var _fade_alpha: float = 1.0
var _orbit_radius: float = 27.5
var _mote_colors: Array[Color] = RUSH_COLORS
var _orbit_speeds: Array[float] = ORBIT_SPEEDS_RUSH
var _motes: Array[Polygon2D] = []
var _mat: ShaderMaterial = null

@onready var aura_rect: ColorRect = $AuraRect
@onready var orbit_sparkles: Node2D = $OrbitSparkles
@onready var trail_particles: CPUParticles2D = $TrailParticles
@onready var spawn_burst: CPUParticles2D = $SpawnBurst

var _scale_tween: Tween
var _pulse_tween: Tween
var _fade_tween: Tween


func _ready() -> void:
	if aura_rect.material is ShaderMaterial:
		_mat = (aura_rect.material as ShaderMaterial).duplicate() as ShaderMaterial
		aura_rect.material = _mat
	_build_motes()
	configure(_mode)
	visible = false
	trail_particles.emitting = false


func _build_motes() -> void:
	var diamond := PackedVector2Array([
		Vector2(0.0, -2.5),
		Vector2(0.9, -0.9),
		Vector2(2.5, 0.0),
		Vector2(0.9, 0.9),
		Vector2(0.0, 2.5),
		Vector2(-0.9, 0.9),
		Vector2(-2.5, 0.0),
		Vector2(-0.9, -0.9),
	])
	for _i in 4:
		var m := Polygon2D.new()
		m.polygon = diamond
		orbit_sparkles.add_child(m)
		_motes.append(m)


func configure(mode: int) -> void:
	_mode = mode
	var sz: float = 58.0 if mode == 0 else 62.0
	var half: float = sz * 0.5
	if aura_rect != null:
		aura_rect.offset_left = -half
		aura_rect.offset_top = -half
		aura_rect.offset_right = half
		aura_rect.offset_bottom = half
		aura_rect.pivot_offset = Vector2(half, half)
	if _mat != null:
		_mat.set_shader_parameter("pixel_size", sz)
		_mat.set_shader_parameter("aura_mode", mode)

	if mode == 0:
		_orbit_radius = 27.5
		_mote_colors = RUSH_COLORS
		_orbit_speeds = ORBIT_SPEEDS_RUSH
		if trail_particles != null:
			trail_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
			trail_particles.emission_sphere_radius = 18.0
			trail_particles.gravity = Vector2(0.0, -18.0)
			trail_particles.radial_accel_min = 0.0
			trail_particles.radial_accel_max = 0.0
			trail_particles.initial_velocity_min = 8.0
			trail_particles.initial_velocity_max = 20.0
			trail_particles.color = Color(1.0, 0.92, 0.52, 0.9)
		if spawn_burst != null:
			spawn_burst.color = Color(1.0, 0.92, 0.58, 1.0)
	else:
		_orbit_radius = 29.5
		_mote_colors = MAGNET_COLORS
		_orbit_speeds = ORBIT_SPEEDS_MAGNET
		if trail_particles != null:
			trail_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
			trail_particles.emission_ring_radius = 28.0
			trail_particles.emission_ring_inner_radius = 22.0
			trail_particles.gravity = Vector2.ZERO
			trail_particles.radial_accel_min = -48.0
			trail_particles.radial_accel_max = -28.0
			trail_particles.initial_velocity_min = 2.0
			trail_particles.initial_velocity_max = 8.0
			trail_particles.color = Color(1.0, 0.86, 0.28, 0.9)
		if spawn_burst != null:
			spawn_burst.color = Color(1.0, 0.84, 0.24, 1.0)

	for i in _motes.size():
		_motes[i].color = _mote_colors[i % _mote_colors.size()]


func activate() -> void:
	_fading_out = false
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	visible = true
	position.y = BASE_POS_Y
	_fade_alpha = 1.0
	orbit_sparkles.visible = true
	trail_particles.emitting = true
	spawn_burst.restart()

	_spawn_scale = Vector2(0.40, 0.40)
	aura_rect.scale = _spawn_scale
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "_spawn_scale", Vector2(1.12, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(self, "_spawn_scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)

	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	if _mat != null:
		_mat.set_shader_parameter("pulse_boost", 1.0)
		_mat.set_shader_parameter("alpha_mult", 1.0)
	_pulse_tween = create_tween()
	_pulse_tween.tween_method(func(v: float) -> void:
		if _mat != null:
			_mat.set_shader_parameter("pulse_boost", v)
	, 1.0, 0.0, 0.30).set_ease(Tween.EASE_OUT)


func deactivate() -> void:
	if _fading_out or not visible:
		return
	_fading_out = true
	trail_particles.emitting = false
	orbit_sparkles.visible = false
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_method(func(v: float) -> void:
		_fade_alpha = v
		if _mat != null:
			_mat.set_shader_parameter("alpha_mult", v)
	, _fade_alpha, 0.0, 0.18).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_callback(func() -> void:
		_fading_out = false
		visible = false
		_fade_alpha = 1.0
	)


func sync_state(delta: float, is_active: bool, owner_visible: bool, time_left: float, target_y: float) -> void:
	_time += delta
	if _fading_out:
		visible = owner_visible
		return
	if not is_active or not owner_visible:
		visible = false
		trail_particles.emitting = false
		return
	if not visible:
		activate()

	visible = true
	orbit_sparkles.visible = true
	trail_particles.emitting = true
	position.y = lerpf(position.y, target_y, minf(1.0, delta * 14.0))

	var breath: float = 1.0 + (0.045 if _mode == 1 else 0.032) * sin(_time * (5.2 if _mode == 1 else 6.0))
	aura_rect.scale = _spawn_scale * breath

	var blink: float = 1.0
	if time_left <= 3.0:
		blink = 0.28 + 0.72 * (0.5 + 0.5 * sin(_time * 24.0))
	if _mat != null:
		_mat.set_shader_parameter("alpha_mult", blink * _fade_alpha)

	var count: int = _motes.size()
	for i in count:
		var ang: float = _time * float(_orbit_speeds[i]) + float(i) * (TAU / float(count))
		var r: float = _orbit_radius + (sin(_time * 4.0 + float(i)) * 2.0)
		var m := _motes[i]
		m.position = Vector2(cos(ang) * r, sin(ang) * r * 0.88)
		var tw: float = 0.65 + 0.42 * (0.5 + 0.5 * sin(_time * 10.0 + float(i) * 1.9))
		m.scale = Vector2.ONE * tw
		var col: Color = _mote_colors[i % _mote_colors.size()]
		col.a = 0.92 * blink * _fade_alpha
		m.color = col
