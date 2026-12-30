extends Node2D

const ORBIT_COLORS: Array[Color] = [
	Color(0.56, 0.98, 1.0, 1.0),
	Color(1.0, 0.62, 0.88, 1.0),
	Color(1.0, 0.92, 0.44, 1.0),
	Color(0.84, 0.72, 1.0, 1.0),
]

const ORBIT_RADII := Vector2(26.5, 11.5)
const ORBIT_TILTS := [-0.42, 0.38, -0.18, 0.56]
const ORBIT_SPEEDS := [2.4, -2.0, 2.8, -2.3]
const BASE_POS_Y := -5.0

var _time: float = 0.0
var _popping: bool = false
var _spawn_scale: Vector2 = Vector2.ONE
var _jelly_scale: Vector2 = Vector2.ONE
var _impact_flash: float = 0.0
var _mat: ShaderMaterial = null

var _back_motes: Array[Polygon2D] = []
var _front_motes: Array[Polygon2D] = []

@onready var bubble_rect: ColorRect = $BubbleRect
@onready var back_sparkles: Node2D = $BackSparkles
@onready var front_sparkles: Node2D = $FrontSparkles
@onready var trail_bubbles: CPUParticles2D = $TrailBubbles
@onready var pop_burst: CPUParticles2D = $PopBurst

var _spawn_tween: Tween
var _jelly_tween: Tween
var _flash_tween: Tween
var _pop_tween: Tween


func _ready() -> void:
	if bubble_rect.material is ShaderMaterial:
		_mat = (bubble_rect.material as ShaderMaterial).duplicate() as ShaderMaterial
		bubble_rect.material = _mat
	_build_orbit_motes()
	visible = false
	trail_bubbles.emitting = false


func _build_orbit_motes() -> void:
	var diamond := PackedVector2Array([
		Vector2(0.0, -3.0),
		Vector2(1.0, -1.0),
		Vector2(3.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 3.0),
		Vector2(-1.0, 1.0),
		Vector2(-3.0, 0.0),
		Vector2(-1.0, -1.0),
	])
	for i in ORBIT_COLORS.size():
		var col := ORBIT_COLORS[i]
		var bm := Polygon2D.new()
		bm.polygon = diamond
		bm.color = col
		back_sparkles.add_child(bm)
		_back_motes.append(bm)

		var fm := Polygon2D.new()
		fm.polygon = diamond
		fm.color = col
		front_sparkles.add_child(fm)
		_front_motes.append(fm)


func activate(hits_left: int = 2) -> void:
	_popping = false
	_kill_pop_tween()
	visible = true
	position.y = BASE_POS_Y
	back_sparkles.visible = true
	front_sparkles.visible = true
	trail_bubbles.emitting = true
	_impact_flash = 0.0
	if _mat != null:
		_mat.set_shader_parameter("pop_progress", 0.0)
		_mat.set_shader_parameter("impact_flash", 0.0)
		_mat.set_shader_parameter("hits_left", float(hits_left))
		_mat.set_shader_parameter("alpha_mult", 1.0)
	_spawn_scale = Vector2(0.35, 0.35)
	_jelly_scale = Vector2.ONE
	bubble_rect.scale = _spawn_scale
	if _spawn_tween and _spawn_tween.is_valid():
		_spawn_tween.kill()
	_spawn_tween = create_tween()
	_spawn_tween.tween_property(self, "_spawn_scale", Vector2(1.14, 1.14), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spawn_tween.tween_property(self, "_spawn_scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)


func trigger_hit_absorb(next_hits: int) -> void:
	if not visible:
		return
	if _mat != null:
		_mat.set_shader_parameter("hits_left", float(next_hits))
	_impact_flash = 1.0
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(v: float) -> void:
		_impact_flash = v
		if _mat != null:
			_mat.set_shader_parameter("impact_flash", v)
	, 1.0, 0.0, 0.28).set_ease(Tween.EASE_OUT)

	if _jelly_tween and _jelly_tween.is_valid():
		_jelly_tween.kill()
	_jelly_scale = Vector2(1.30, 0.78)
	_jelly_tween = create_tween()
	_jelly_tween.tween_property(self, "_jelly_scale", Vector2(0.88, 1.14), 0.10).set_ease(Tween.EASE_OUT)
	_jelly_tween.tween_property(self, "_jelly_scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	pop_burst.restart()


func trigger_pop() -> void:
	if _popping or not visible:
		return
	_popping = true
	trail_bubbles.emitting = false
	back_sparkles.visible = false
	front_sparkles.visible = false
	pop_burst.restart()
	_kill_pop_tween()
	_pop_tween = create_tween()
	_pop_tween.tween_method(func(v: float) -> void:
		if _mat != null:
			_mat.set_shader_parameter("pop_progress", v)
	, 0.0, 1.0, 0.24).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_callback(func() -> void:
		_popping = false
		if GameState.has_powerup(GameState.TimedPowerup.BUBBLE_SHIELD):
			activate(GameState.get_powerup_hits_left(GameState.TimedPowerup.BUBBLE_SHIELD))
		else:
			visible = false
			if _mat != null:
				_mat.set_shader_parameter("pop_progress", 0.0)
	)


func sync_state(delta: float, is_active: bool, owner_visible: bool, hits_left: int, time_left: float, target_y: float) -> void:
	_time += delta
	if _popping:
		visible = owner_visible
		return
	if not is_active or not owner_visible:
		visible = false
		trail_bubbles.emitting = false
		return

	if not visible:
		activate(hits_left)

	visible = true
	back_sparkles.visible = true
	front_sparkles.visible = true
	trail_bubbles.emitting = true
	position.y = lerpf(position.y, target_y, minf(1.0, delta * 14.0))

	var breath_x := 1.0 + 0.035 * sin(_time * 4.4)
	var breath_y := 1.0 - 0.035 * sin(_time * 4.4)
	bubble_rect.scale = Vector2(
		_spawn_scale.x * _jelly_scale.x * breath_x,
		_spawn_scale.y * _jelly_scale.y * breath_y
	)

	var alpha_mult := 1.0
	if time_left <= 3.0:
		alpha_mult = 0.30 + 0.70 * (0.5 + 0.5 * sin(_time * 24.0))
	if _mat != null:
		_mat.set_shader_parameter("hits_left", float(hits_left))
		_mat.set_shader_parameter("alpha_mult", alpha_mult)

	_update_orbit_motes(alpha_mult)


func _update_orbit_motes(alpha_mult: float) -> void:
	var count := _back_motes.size()
	for i in count:
		var ang: float = _time * float(ORBIT_SPEEDS[i]) + float(i) * (TAU / float(count))
		var ex: float = cos(ang) * ORBIT_RADII.x
		var ey: float = sin(ang) * ORBIT_RADII.y
		var tilt: float = float(ORBIT_TILTS[i])
		var rx := ex * cos(tilt) - ey * sin(tilt)
		var ry := ex * sin(tilt) + ey * cos(tilt)
		var depth_front := sin(ang) >= 0.0
		var twinkle := 0.65 + 0.40 * (0.5 + 0.5 * sin(_time * 9.0 + float(i) * 1.7))
		var s := Vector2.ONE * (twinkle * (1.0 if depth_front else 0.78))
		var col := ORBIT_COLORS[i]
		col.a = (0.95 if depth_front else 0.62) * alpha_mult
		var bm := _back_motes[i]
		var fm := _front_motes[i]
		bm.position = Vector2(rx, ry)
		fm.position = Vector2(rx, ry)
		bm.scale = s
		fm.scale = s
		bm.color = col
		fm.color = col
		bm.visible = not depth_front
		fm.visible = depth_front


func _kill_pop_tween() -> void:
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
