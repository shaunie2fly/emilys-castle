extends Node2D

const STAR_SPARKLE_TEX := preload("res://art/ui/logo_sparkle_star.png")

const GOLD := Color(0.976, 0.78, 0.31, 1.0)
const CREAM := Color(1.0, 0.98, 0.86, 1.0)
const LAVENDER := Color(0.847, 0.706, 1.0, 1.0)
const BERRY := Color(0.878, 0.427, 0.58, 1.0)
const CYAN := Color(0.549, 0.941, 1.0, 1.0)

var is_active: bool = false

var _time: float = 0.0
var _progress: float = 0.0
var _landing_offset_y: float = 120.0
var _front: _FrontOverlay
var _orbit_stars: Array[Sprite2D] = []
var _trail_particles: CPUParticles2D
var _pop_particles: CPUParticles2D


class _FrontOverlay extends Node2D:
	var owner_fx: Node2D

	func _draw() -> void:
		if owner_fx != null and owner_fx.has_method("_draw_front"):
			owner_fx._draw_front(self)


func _ready() -> void:
	z_index = -1

	_front = _FrontOverlay.new()
	_front.name = "FrontLayer"
	_front.owner_fx = self
	_front.z_index = 2
	_front.visible = false
	add_child(_front)

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 0.85, 1.0])
	ramp.colors = PackedColorArray([
		CREAM,
		GOLD,
		BERRY,
		CYAN,
		Color(LAVENDER.r, LAVENDER.g, LAVENDER.b, 0.0),
	])

	_trail_particles = CPUParticles2D.new()
	_trail_particles.name = "TrailParticles"
	_trail_particles.emitting = false
	_trail_particles.local_coords = false
	_trail_particles.amount = 24
	_trail_particles.lifetime = 0.75
	_trail_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail_particles.emission_sphere_radius = 15.0
	_trail_particles.direction = Vector2(0, -1)
	_trail_particles.spread = 55.0
	_trail_particles.gravity = Vector2(0, -14.0)
	_trail_particles.initial_velocity_min = 6.0
	_trail_particles.initial_velocity_max = 18.0
	_trail_particles.scale_amount_min = 1.0
	_trail_particles.scale_amount_max = 2.6
	_trail_particles.color_ramp = ramp
	add_child(_trail_particles)

	_pop_particles = CPUParticles2D.new()
	_pop_particles.name = "PopBurst"
	_pop_particles.emitting = false
	_pop_particles.one_shot = true
	_pop_particles.explosiveness = 0.9
	_pop_particles.local_coords = false
	_pop_particles.amount = 32
	_pop_particles.lifetime = 0.65
	_pop_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_pop_particles.emission_sphere_radius = 6.0
	_pop_particles.direction = Vector2(0, -1)
	_pop_particles.spread = 180.0
	_pop_particles.gravity = Vector2(0, 18.0)
	_pop_particles.initial_velocity_min = 24.0
	_pop_particles.initial_velocity_max = 68.0
	_pop_particles.scale_amount_min = 1.2
	_pop_particles.scale_amount_max = 2.8
	_pop_particles.color_ramp = ramp
	add_child(_pop_particles)

	_orbit_stars.clear()
	var star_tints := [CREAM, GOLD, CYAN, BERRY]
	for i in 4:
		var sp := Sprite2D.new()
		sp.texture = STAR_SPARKLE_TEX
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.modulate = star_tints[i]
		sp.visible = false
		add_child(sp)
		_orbit_stars.append(sp)


func activate(landing_offset_y: float) -> void:
	is_active = true
	_time = 0.0
	_progress = 0.0
	_landing_offset_y = maxf(0.0, landing_offset_y)
	_front.visible = true
	for sp in _orbit_stars:
		sp.visible = true
	_trail_particles.emitting = true
	_trail_particles.restart()
	_update_orbit_stars()
	queue_redraw()
	_front.queue_redraw()


func update_fx(delta: float, progress: float, landing_offset_y: float) -> void:
	if not is_active:
		return
	_time += delta
	_progress = clampf(progress, 0.0, 1.0)
	_landing_offset_y = maxf(0.0, landing_offset_y)
	_update_orbit_stars()
	queue_redraw()
	_front.queue_redraw()


func deactivate_and_pop() -> void:
	is_active = false
	_front.visible = false
	for sp in _orbit_stars:
		sp.visible = false
	_trail_particles.emitting = false
	_pop_particles.restart()
	queue_redraw()
	_front.queue_redraw()


func _update_orbit_stars() -> void:
	var count := _orbit_stars.size()
	for i in count:
		var sp := _orbit_stars[i]
		var ang := _time * 4.4 + float(i) * (TAU / float(count))
		var rx := 22.0 + sin(_time * 3.0 + float(i)) * 1.5
		var ry := 7.5
		var x := cos(ang) * rx
		var y := sin(ang) * ry - 2.0 + sin(_time * 2.8 + float(i) * 1.4) * 5.0
		sp.position = Vector2(x, y)
		var in_front := sin(ang) >= 0.0
		sp.z_index = 3 if in_front else -1
		var depth_s := (0.62 if in_front else 0.42) + 0.16 * (0.5 + 0.5 * sin(_time * 9.0 + float(i) * 1.7))
		sp.scale = Vector2(depth_s, depth_s)
		sp.rotation = _time * (1.8 if i % 2 == 0 else -1.8)
		sp.modulate.a = 0.96 if in_front else 0.58


func _draw() -> void:
	if not is_active:
		return

	# 1. Vertical Starlight Moonbeam anchored to landing spot below
	var beam_top := -90.0
	var beam_bottom := maxf(18.0, _landing_offset_y + 16.0)
	var pulse := 0.5 + 0.5 * sin(_time * 7.5)
	var taper := lerpf(1.0, 0.52, _progress * _progress)
	var outer_half := (15.0 + 2.5 * pulse) * taper
	var inner_half := (6.5 + 1.5 * pulse) * taper
	var outer_col := Color(LAVENDER.r, LAVENDER.g, LAVENDER.b, 0.14 + 0.06 * pulse)
	var inner_col := Color(CREAM.r, CREAM.g, CREAM.b, 0.18 + 0.08 * pulse)

	draw_rect(Rect2(-outer_half, beam_top, outer_half * 2.0, beam_bottom - beam_top), outer_col)
	draw_rect(Rect2(-inner_half, beam_top, inner_half * 2.0, beam_bottom - beam_top), inner_col)
	# Landing halo shimmer where moonbeam meets the floor
	_draw_ellipse(self, Vector2(0, beam_bottom - 2.0), outer_half * 1.15, 4.2, Color(GOLD.r, GOLD.g, GOLD.b, 0.24 + 0.12 * pulse), false)

	# 2. Tilted spinning celestial rune halo under Emily's boots
	var ring_center := Vector2(0, 14.0)
	var ring_rx := 17.5
	var ring_ry := 5.5
	_draw_ellipse(self, ring_center, ring_rx + 3.0, ring_ry + 1.4, Color(LAVENDER.r, LAVENDER.g, LAVENDER.b, 0.20), true)
	_draw_ellipse(self, ring_center, ring_rx, ring_ry, Color(GOLD.r, GOLD.g, GOLD.b, 0.85), false, 1.5)
	_draw_ellipse(self, ring_center, ring_rx * 0.68, ring_ry * 0.68, Color(CREAM.r, CREAM.g, CREAM.b, 0.72), false, 1.0)

	# Rotating 6-point compass lines & rune dots around the tilted circle
	var spin := _time * 3.2
	for k in 3:
		var a1 := spin + float(k) * (PI / 3.0)
		var p1 := ring_center + Vector2(cos(a1) * ring_rx * 0.92, sin(a1) * ring_ry * 0.92)
		var p2 := ring_center - Vector2(cos(a1) * ring_rx * 0.92, sin(a1) * ring_ry * 0.92)
		draw_line(p1, p2, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1.0)
	for k in 6:
		var ak := spin + float(k) * (TAU / 6.0)
		var dot_pos := ring_center + Vector2(cos(ak) * ring_rx, sin(ak) * ring_ry)
		draw_circle(dot_pos, 1.3, CREAM if k % 2 == 0 else LAVENDER)

	# 3. Back half of twin 3D double-helix ribbons (sin(ang) < 0)
	_draw_helix_pass(self, false)


func _draw_front(canvas: Node2D) -> void:
	if not is_active:
		return

	# 1. Front half of twin 3D double-helix ribbons (sin(ang) >= 0)
	_draw_helix_pass(canvas, true)

	# 2. Iridescent protective fairy bubble
	var wobble_x := 20.5 + sin(_time * 6.5) * 0.8
	var wobble_y := 21.5 + cos(_time * 6.5) * 0.8
	var bubble_center := Vector2(0, -1.0)
	_draw_ellipse(canvas, bubble_center, wobble_x, wobble_y, Color(LAVENDER.r, LAVENDER.g, LAVENDER.b, 0.14), true)
	_draw_ellipse(canvas, bubble_center, wobble_x, wobble_y, Color(GOLD.r, GOLD.g, GOLD.b, 0.48 + 0.18 * sin(_time * 8.0)), false, 1.3)
	_draw_ellipse(canvas, bubble_center, wobble_x - 1.5, wobble_y - 1.5, Color(CREAM.r, CREAM.g, CREAM.b, 0.28), false, 1.0)

	# Crisp upper-left curved specular highlight + opposite aqua-pink bounce glint
	var spec_pts := PackedVector2Array([
		bubble_center + Vector2(-wobble_x * 0.62, -wobble_y * 0.28),
		bubble_center + Vector2(-wobble_x * 0.48, -wobble_y * 0.56),
		bubble_center + Vector2(-wobble_x * 0.22, -wobble_y * 0.72),
	])
	canvas.draw_polyline(spec_pts, Color(CREAM.r, CREAM.g, CREAM.b, 0.82), 1.6)
	canvas.draw_circle(bubble_center + Vector2(-wobble_x * 0.10, -wobble_y * 0.74), 1.1, CREAM)

	var bounce_pts := PackedVector2Array([
		bubble_center + Vector2(wobble_x * 0.34, wobble_y * 0.66),
		bubble_center + Vector2(wobble_x * 0.56, wobble_y * 0.46),
	])
	canvas.draw_polyline(bounce_pts, Color(CYAN.r, CYAN.g, CYAN.b, 0.55), 1.2)


func _draw_helix_pass(canvas: Node2D, front_half: bool) -> void:
	var steps := 24
	for strand in 2:
		var phase_offset := float(strand) * PI
		var base_col := GOLD if strand == 0 else BERRY
		var core_col := CREAM if strand == 0 else LAVENDER
		var prev_pt := Vector2.ZERO
		var prev_front := false
		var has_prev := false
		for s in range(steps + 1):
			var u := float(s) / float(steps)
			var y := lerpf(-22.0, 15.0, u)
			var radius_x := lerpf(11.0, 17.0, u)
			var ang := u * TAU * 1.6 - _time * 6.0 + phase_offset
			var pt := Vector2(cos(ang) * radius_x, y + sin(ang) * 2.2)
			var is_front := sin(ang) >= 0.0
			if has_prev and (is_front == front_half or prev_front == front_half):
				var edge_fade := sin(u * PI)
				var alpha := (0.78 if front_half else 0.42) * clampf(edge_fade * 1.35, 0.15, 1.0)
				canvas.draw_line(prev_pt, pt, Color(base_col.r, base_col.g, base_col.b, alpha), 2.2)
				canvas.draw_line(prev_pt, pt, Color(core_col.r, core_col.g, core_col.b, alpha * 0.85), 1.0)
			prev_pt = pt
			prev_front = is_front
			has_prev = true


func _draw_ellipse(canvas: Node2D, center: Vector2, rx: float, ry: float, col: Color, filled: bool, width: float = 1.0) -> void:
	var pts := PackedVector2Array()
	var segs := 24
	for i in range(segs + (0 if filled else 1)):
		var a := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	if filled:
		canvas.draw_colored_polygon(pts, col)
	else:
		canvas.draw_polyline(pts, col, width)
