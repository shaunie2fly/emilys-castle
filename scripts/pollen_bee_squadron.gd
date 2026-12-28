@tool
extends Node2D

enum FormationPattern {
	SINE_WAVE_PASS = 0,
	SINE_WAVE_PATROL = 1,
	SWOOP_LOOP = 2,
	FIGURE_EIGHT_FLOCK = 3,
}

const POLLEN_BEE_SCENE := preload("res://scenes/entities/pollen_bee.tscn")
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export var bee_count: int = 4:
	set(v):
		bee_count = clampi(v, 1, 8)
		if Engine.is_editor_hint():
			queue_redraw()

@export var member_spacing_time: float = 0.24:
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

@export var fly_speed: float = 78.0:
	set(v):
		fly_speed = maxf(10.0, v)
		if Engine.is_editor_hint():
			queue_redraw()

@export var wave_amplitude: float = 28.0:
	set(v):
		wave_amplitude = v
		if Engine.is_editor_hint():
			queue_redraw()

@export var wave_frequency: float = 3.2:
	set(v):
		wave_frequency = v
		if Engine.is_editor_hint():
			queue_redraw()

@export var patrol_span: float = 220.0:
	set(v):
		patrol_span = maxf(48.0, v)
		if Engine.is_editor_hint():
			queue_redraw()

@export var activation_distance: float = 290.0
@export var allow_pollen_attacks: bool = true
@export var squadron_fire_interval: float = 1.6
@export var drop_squadron_bonus: bool = true
@export var bee_max_hp: int = 1

var _activated: bool = false
var _elapsed: float = 0.0
var _fire_timer: float = 0.8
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
	var is_continuous := formation_pattern in [FormationPattern.SINE_WAVE_PATROL, FormationPattern.FIGURE_EIGHT_FLOCK]
	if is_continuous:
		_activated = true
		_elapsed = float(bee_count) * member_spacing_time + 0.5
		for i in bee_count:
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

	# Spawn staggered members for pass/swoop waves as their time offset opens
	if formation_pattern in [FormationPattern.SINE_WAVE_PASS, FormationPattern.SWOOP_LOOP]:
		while _members.size() < bee_count:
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
		var bee: Node2D = entry["node"]
		if bee == null or not is_instance_valid(bee):
			entry["done"] = true
			continue
		if bee.has_method("is_alive") and not bee.is_alive():
			continue

		var idx := int(entry["index"])
		var t_i := _elapsed - float(idx) * member_spacing_time
		var local_pos := _eval_path_local(t_i)

		if formation_pattern == FormationPattern.SINE_WAVE_PASS and absf(local_pos.x) > despawn_dist:
			entry["done"] = true
			bee.mark_escaped()
			continue
		elif formation_pattern == FormationPattern.SWOOP_LOOP and (t_i / swoop_dur) > 1.35:
			entry["done"] = true
			bee.mark_escaped()
			continue

		var p_prev := _eval_path_local(t_i - 0.016)
		var p_next := _eval_path_local(t_i + 0.016)
		var vel := (p_next - p_prev) / 0.032
		bee.set_flight_pose(global_position + local_pos, vel)

	if allow_pollen_attacks and player != null:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = squadron_fire_interval
			_try_staggered_shot(player.global_position)


func _spawn_member(idx: int) -> void:
	var bee := POLLEN_BEE_SCENE.instantiate()
	bee.squadron_controlled = true
	bee.max_hp = bee_max_hp
	bee.initial_direction = fly_direction
	bee.projectile_parent = get_parent() if get_parent() else get_tree().current_scene
	var t_i := maxf(0.0, _elapsed - float(idx) * member_spacing_time)
	var local_pos := _eval_path_local(t_i)
	bee.global_position = global_position + local_pos
	bee.defeated.connect(_on_member_defeated)
	bee.escaped.connect(_on_member_escaped)
	add_child(bee)
	_members.append({ "index": idx, "node": bee, "done": false })


func _try_staggered_shot(target_pos: Vector2) -> void:
	if _members.is_empty():
		return
	var total := _members.size()
	for offset in total:
		var idx := (_fire_cursor + offset) % total
		var entry := _members[idx]
		if bool(entry["done"]):
			continue
		var bee: Node2D = entry["node"]
		if bee == null or not is_instance_valid(bee) or not bee.is_alive():
			continue
		if absf(bee.global_position.x - target_pos.x) > 250.0:
			continue
		if bee.trigger_pollen_attack(target_pos):
			_fire_cursor = (idx + 1) % total
			return


func _on_member_defeated(bee_node: Node2D, defeat_pos: Vector2) -> void:
	for entry in _members:
		if entry["node"] == bee_node:
			entry["done"] = true
			break
	_killed_count += 1
	_last_defeat_pos = defeat_pos
	_check_squadron_clear()


func _on_member_escaped(bee_node: Node2D) -> void:
	for entry in _members:
		if entry["node"] == bee_node:
			entry["done"] = true
			break
	_escaped_count += 1


func _check_squadron_clear() -> void:
	if _rewarded or not drop_squadron_bonus:
		return
	if _killed_count >= bee_count and _escaped_count == 0:
		_rewarded = true
		_spawn_clear_reward(_last_defeat_pos)


func _spawn_clear_reward(pos: Vector2) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("squadron_clear", 0.0, 0.0, 1.0)

	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return

	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = pos + Vector2(0.0, -18.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", "SQUADRON CLEAR!", Color(1.0, 0.92, 0.25, 1.0))

	if GameState.is_demo_mode:
		return
	var star_vels := [Vector2(-75.0, -145.0), Vector2(0.0, -175.0), Vector2(75.0, -145.0)]
	for vel in star_vels:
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
			return Vector2(
				dir * sin(t * omega) * half_span,
				sin(t * wave_frequency) * wave_amplitude
			)
		FormationPattern.SWOOP_LOOP:
			var total_dur := maxf(patrol_span, 260.0) / maxf(fly_speed, 20.0)
			var u := t / total_dur
			var x := dir * (fly_speed * t + sin(u * TAU) * 18.0)
			var y := -wave_amplitude + sin(clampf(u, 0.0, 1.4) * PI) * (wave_amplitude * 2.4) + sin(t * wave_frequency) * (wave_amplitude * 0.18)
			return Vector2(x, y)
		FormationPattern.FIGURE_EIGHT_FLOCK:
			var rx := patrol_span * 0.5
			var ry := wave_amplitude
			var f := fly_speed / maxf(rx * 1.5, 32.0)
			return Vector2(
				dir * sin(t * f) * rx,
				sin(t * 2.0 * f) * ry
			)
		_:
			# SINE_WAVE_PASS (Wonder Boy III wave)
			return Vector2(
				dir * fly_speed * t,
				sin(t * wave_frequency) * wave_amplitude
			)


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

	var steps := 48
	var col := Color(1.0, 0.88, 0.28, 0.55)
	for i in steps:
		if i % 2 == 1:
			continue
		var t0 := float(i) / float(steps) * max_t
		var t1 := float(i + 1) / float(steps) * max_t
		draw_line(_eval_path_local(t0), _eval_path_local(t1), col, 1.5)

	for m in bee_count:
		var pt := _eval_path_local(float(m) * member_spacing_time)
		draw_circle(pt, 3.5, Color(1.0, 0.75, 0.18, 0.8))
