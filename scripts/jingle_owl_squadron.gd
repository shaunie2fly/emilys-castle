@tool
extends Node2D

enum FormationPattern {
	SINE_WAVE_PASS = 0,
	SINE_WAVE_PATROL = 1,
	SWOOP_LOOP = 2,
	FIGURE_EIGHT_FLOCK = 3,
}

const JINGLE_OWL_SCENE := preload("res://scenes/entities/jingle_owl.tscn")
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export var owl_count: int = 4:
	set(v):
		owl_count = clampi(v, 1, 8)
		if Engine.is_editor_hint():
			queue_redraw()

@export var member_spacing_time: float = 0.26:
	set(v):
		member_spacing_time = maxf(0.05, v)
		if Engine.is_editor_hint():
			queue_redraw()

@export_enum("SineWavePass", "SineWavePatrol", "SwoopLoop", "FigureEightFlock") var formation_pattern: int = 0:
	set(v):
		formation_pattern = v
		if Engine.is_editor_hint():
			queue_redraw()

@export var fly_direction: int = -1:
	set(v):
		fly_direction = 1 if v >= 0 else -1
		if Engine.is_editor_hint():
			queue_redraw()

@export var fly_speed: float = 76.0:
	set(v):
		fly_speed = maxf(10.0, v)
		if Engine.is_editor_hint():
			queue_redraw()

@export var wave_amplitude: float = 26.0:
	set(v):
		wave_amplitude = v
		if Engine.is_editor_hint():
			queue_redraw()

@export var wave_frequency: float = 3.0:
	set(v):
		wave_frequency = v
		if Engine.is_editor_hint():
			queue_redraw()

@export var patrol_span: float = 200.0:
	set(v):
		patrol_span = maxf(48.0, v)
		if Engine.is_editor_hint():
			queue_redraw()

@export var activation_distance: float = 280.0
@export var allow_ornament_drops: bool = true
@export var squadron_fire_interval: float = 1.75
@export var drop_squadron_bonus: bool = true
@export var owl_max_hp: int = 1

var _activated: bool = false
var _elapsed: float = 0.0
var _fire_timer: float = 0.9
var _fire_cursor: int = 0
var _killed_count: int = 0
var _escaped_count: int = 0
var _rewarded: bool = false
var _last_defeat_pos: Vector2 = Vector2.ZERO
var _members: Array[Dictionary] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	_last_defeat_pos = global_position
	if formation_pattern in [FormationPattern.SINE_WAVE_PATROL, FormationPattern.FIGURE_EIGHT_FLOCK]:
		_activated = true
		_elapsed = float(owl_count) * member_spacing_time + 0.5
		for i in owl_count:
			_spawn_member(i)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not _activated:
		if player == null:
			return
		if absf(player.global_position.x - global_position.x) <= activation_distance:
			_activated = true
			_elapsed = 0.0
			_fire_timer = squadron_fire_interval * 0.6
		else:
			return

	_elapsed += delta
	if formation_pattern in [FormationPattern.SINE_WAVE_PASS, FormationPattern.SWOOP_LOOP]:
		while _members.size() < owl_count:
			var next_idx := _members.size()
			if _elapsed >= float(next_idx) * member_spacing_time:
				_spawn_member(next_idx)
			else:
				break

	var despawn_dist := maxf(patrol_span * 2.2, 560.0)
	var swoop_dur := maxf(patrol_span, 260.0) / maxf(fly_speed, 20.0)

	for entry in _members:
		if bool(entry["done"]):
			continue
		var owl: Node2D = entry["node"]
		if owl == null or not is_instance_valid(owl):
			entry["done"] = true
			continue
		if owl.has_method("is_alive") and not owl.is_alive():
			continue

		var idx := int(entry["index"])
		var t_i := _elapsed - float(idx) * member_spacing_time
		var local_pos := _eval_path_local(t_i)

		if formation_pattern == FormationPattern.SINE_WAVE_PASS and absf(local_pos.x) > despawn_dist:
			entry["done"] = true
			owl.mark_escaped()
			continue
		elif formation_pattern == FormationPattern.SWOOP_LOOP and (t_i / swoop_dur) > 1.35:
			entry["done"] = true
			owl.mark_escaped()
			continue

		var vel := (_eval_path_local(t_i + 0.016) - _eval_path_local(t_i - 0.016)) / 0.032
		owl.set_flight_pose(global_position + local_pos, vel)

	if allow_ornament_drops and player != null:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = squadron_fire_interval
			_try_staggered_shot(player.global_position)


func _spawn_member(idx: int) -> void:
	var owl := JINGLE_OWL_SCENE.instantiate()
	owl.squadron_controlled = true
	owl.max_hp = owl_max_hp
	owl.initial_direction = fly_direction
	owl.projectile_parent = get_parent() if get_parent() else get_tree().current_scene
	var t_i := maxf(0.0, _elapsed - float(idx) * member_spacing_time)
	owl.global_position = global_position + _eval_path_local(t_i)
	owl.defeated.connect(_on_member_defeated)
	owl.escaped.connect(_on_member_escaped)
	add_child(owl)
	_members.append({ "index": idx, "node": owl, "done": false })


func _try_staggered_shot(target_pos: Vector2) -> void:
	if _members.is_empty():
		return
	var total := _members.size()
	for offset in total:
		var idx := (_fire_cursor + offset) % total
		var entry := _members[idx]
		if bool(entry["done"]):
			continue
		var owl: Node2D = entry["node"]
		if owl == null or not is_instance_valid(owl) or not owl.is_alive():
			continue
		if absf(owl.global_position.x - target_pos.x) > 250.0:
			continue
		if owl.trigger_attack(target_pos):
			_fire_cursor = (idx + 1) % total
			return


func _on_member_defeated(owl_node: Node2D, defeat_pos: Vector2) -> void:
	for entry in _members:
		if entry["node"] == owl_node:
			entry["done"] = true
			break
	_killed_count += 1
	_last_defeat_pos = defeat_pos
	if not _rewarded and drop_squadron_bonus and _killed_count >= owl_count and _escaped_count == 0:
		_rewarded = true
		_spawn_clear_reward(_last_defeat_pos)


func _on_member_escaped(owl_node: Node2D) -> void:
	for entry in _members:
		if entry["node"] == owl_node:
			entry["done"] = true
			break
	_escaped_count += 1


func _spawn_clear_reward(pos: Vector2) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("xmas_chime", 0.0, 0.0, 1.0)
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = pos + Vector2(0.0, -18.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", "HOLIDAY CLEAR!", Color(1.0, 0.92, 0.35, 1.0))
	if GameState.is_demo_mode:
		return
	for vel in [Vector2(-75.0, -145.0), Vector2(0.0, -175.0), Vector2(75.0, -145.0)]:
		var star := GOLDEN_STAR_SCENE.instantiate()
		star.global_position = pos
		parent.call_deferred("add_child", star)
		star.call_deferred("launch", vel)


func _eval_path_local(t: float) -> Vector2:
	var dir := float(1 if fly_direction >= 0 else -1)
	match formation_pattern:
		FormationPattern.SINE_WAVE_PATROL:
			var half_span := patrol_span * 0.5
			var omega := fly_speed / maxf(half_span, 24.0)
			return Vector2(dir * sin(t * omega) * half_span, sin(t * wave_frequency) * wave_amplitude)
		FormationPattern.SWOOP_LOOP:
			var total_dur := maxf(patrol_span, 260.0) / maxf(fly_speed, 20.0)
			var u := t / total_dur
			return Vector2(
				dir * (fly_speed * t + sin(u * TAU) * 18.0),
				-wave_amplitude + sin(clampf(u, 0.0, 1.4) * PI) * (wave_amplitude * 2.4) + sin(t * wave_frequency) * (wave_amplitude * 0.18)
			)
		FormationPattern.FIGURE_EIGHT_FLOCK:
			var rx := patrol_span * 0.5
			var ry := wave_amplitude
			var f := fly_speed / maxf(rx * 1.5, 32.0)
			return Vector2(dir * sin(t * f) * rx, sin(t * 2.0 * f) * ry)
		_:
			return Vector2(dir * fly_speed * t, sin(t * wave_frequency) * wave_amplitude)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var max_t := 4.5
	if formation_pattern == FormationPattern.SWOOP_LOOP:
		max_t = (maxf(patrol_span, 260.0) / maxf(fly_speed, 20.0)) * 1.25
	elif formation_pattern == FormationPattern.SINE_WAVE_PATROL:
		max_t = TAU / maxf(fly_speed / maxf(patrol_span * 0.5, 24.0), 0.2)
	elif formation_pattern == FormationPattern.FIGURE_EIGHT_FLOCK:
		max_t = TAU / maxf(fly_speed / maxf(patrol_span * 0.75, 32.0), 0.2)
	for i in 48:
		if i % 2 == 1:
			continue
		var t0 := float(i) / 48.0 * max_t
		var t1 := float(i + 1) / 48.0 * max_t
		draw_line(_eval_path_local(t0), _eval_path_local(t1), Color(0.7, 0.94, 1.0, 0.55), 1.5)
	for m in owl_count:
		draw_circle(_eval_path_local(float(m) * member_spacing_time), 3.5, Color(1.0, 0.85, 0.35, 0.85))
