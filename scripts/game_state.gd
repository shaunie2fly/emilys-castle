extends Node

signal health_changed(health: int, max_health: int, has_golden_heart: bool)
signal magic_changed(magic: float, max_magic: float)
signal cubes_changed(collected: int, required: int)
signal cube_freed_at_screen_pos(screen_pos: Vector2, slot_index: int, total_collected: int, required: int)
signal stars_changed(stars_collected: int)
signal star_collected_at_screen_pos(screen_pos: Vector2, amount: int)
signal inventory_changed()
signal dialogue_requested(speaker: String, lines: Array)
signal dialogue_state_changed(is_open: bool)
signal upgrade_unlocked(upgrade_id: String)
signal combo_changed(count: int, time_left: float, max_time: float)
signal powerup_started(type: int, duration: float)
signal powerup_refreshed(type: int, duration: float)
signal powerup_hit_absorbed(type: int, hits_left: int)
signal powerup_ended(type: int)
signal powerup_expiring_tick(type: int, seconds_left: int)

enum TimedPowerup { STARLIGHT_RUSH, TRIPLE_SPREAD, BUBBLE_SHIELD, STAR_MAGNET }

const CONTROLLER_SETTINGS_PATH := "user://controller_settings.cfg"
const RECORDS_PATH := "user://records.cfg"
const COMBO_WINDOW := 3.5
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const MAX_ACTIVE_POWERUPS := 2
const POWERUP_DURATIONS := {
	TimedPowerup.STARLIGHT_RUSH: 12.0,
	TimedPowerup.TRIPLE_SPREAD: 14.0,
	TimedPowerup.BUBBLE_SHIELD: 12.0,
	TimedPowerup.STAR_MAGNET: 15.0,
}
const BUBBLE_SHIELD_MAX_HITS := 2

var max_health: int = 6
var health: int = 6
var has_golden_heart: bool = false

var max_magic: float = 100.0
var magic: float = 100.0

var has_broom: bool = false:
	set(value):
		has_broom = value
		inventory_changed.emit()

var has_comet_wand: bool = false:
	set(value):
		has_comet_wand = value
		inventory_changed.emit()

var has_springy_boots: bool = false:
	set(value):
		has_springy_boots = value
		inventory_changed.emit()

var has_main_star: bool = false
var _active_powerups: Array[Dictionary] = []

var cubes_collected: int = 0
var cubes_required: int = 3
var stars_collected: int = 0
var current_stage: int = 1
var last_safe_position: Vector2 = Vector2.ZERO
var dialogue_active: bool = false
var rumble_enabled: bool = true
var is_demo_mode: bool = false
var _hitstop_active: bool = false
var combo_count: int = 0
var _combo_timer: float = 0.0
var stage_damage_taken: int = 0
var stage_secrets_found: int = 0
var stage_records: Dictionary = {}


func _ready() -> void:
	load_controller_settings()
	load_records()


func _process(delta: float) -> void:
	if get_tree().paused or is_demo_mode:
		return
	if _combo_timer > 0.0:
		_combo_timer = maxf(0.0, _combo_timer - delta)
		if _combo_timer <= 0.0 and combo_count > 0:
			combo_count = 0
			combo_changed.emit(0, 0.0, COMBO_WINDOW)
	if _active_powerups.is_empty():
		return
	var expired_types: Array[int] = []
	for entry in _active_powerups:
		entry["time_left"] = float(entry["time_left"]) - delta
		var left: float = float(entry["time_left"])
		if left <= 0.0:
			expired_types.append(int(entry["type"]))
		elif left <= 3.0:
			var sec := int(ceil(left))
			var last_warn := int(entry.get("last_warn_sec", 4))
			if sec >= 1 and sec < last_warn:
				entry["last_warn_sec"] = sec
				var ptype := int(entry["type"])
				powerup_expiring_tick.emit(ptype, sec)
				var audio_mgr := get_node_or_null("/root/AudioManager")
				if audio_mgr != null and audio_mgr.has_method("play_sfx"):
					audio_mgr.play_sfx("powerup_expiring")
	for expired_type in expired_types:
		for i in range(_active_powerups.size() - 1, -1, -1):
			if int(_active_powerups[i]["type"]) == expired_type:
				_active_powerups.remove_at(i)
		powerup_ended.emit(expired_type)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		has_broom = not has_broom
		if has_broom:
			magic = max_magic
			magic_changed.emit(magic, max_magic)


func start_stage(stage_num: int, required_cubes: int = 3) -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false
	current_stage = stage_num
	cubes_collected = 0
	cubes_required = required_cubes
	has_main_star = false
	magic = max_magic
	dialogue_active = false
	combo_count = 0
	_combo_timer = 0.0
	stage_damage_taken = 0
	stage_secrets_found = 0
	clear_timed_powerups()
	combo_changed.emit(0, 0.0, COMBO_WINDOW)
	cubes_changed.emit(cubes_collected, cubes_required)
	magic_changed.emit(magic, max_magic)
	dialogue_state_changed.emit(false)


func reset_level_state() -> void:
	start_stage(current_stage, cubes_required)


func reset_new_game() -> void:
	is_demo_mode = false
	Engine.time_scale = 1.0
	_hitstop_active = false
	health = max_health
	has_golden_heart = false
	has_broom = false
	has_comet_wand = false
	has_springy_boots = false
	has_main_star = false
	clear_timed_powerups()
	stars_collected = 0
	cubes_collected = 0
	cubes_required = 3
	magic = max_magic
	dialogue_active = false
	health_changed.emit(health, max_health, has_golden_heart)
	magic_changed.emit(magic, max_magic)
	stars_changed.emit(stars_collected)
	cubes_changed.emit(cubes_collected, cubes_required)
	inventory_changed.emit()
	dialogue_state_changed.emit(false)


func damage_player(amount: int = 1) -> String:
	if not is_demo_mode:
		stage_damage_taken += amount
	if has_golden_heart:
		has_golden_heart = false
		health_changed.emit(health, max_health, has_golden_heart)
		return "golden_popped"
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health, has_golden_heart)
	return "defeated" if health <= 0 else "damaged"


func heal_player(amount: int = 2) -> bool:
	if health >= max_health:
		return false
	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health, has_golden_heart)
	return true


func grant_golden_heart() -> void:
	has_golden_heart = true
	health_changed.emit(health, max_health, has_golden_heart)


func unlock_comet_wand() -> void:
	if not has_comet_wand:
		has_comet_wand = true


func unlock_springy_boots() -> void:
	if not has_springy_boots:
		has_springy_boots = true
		upgrade_unlocked.emit("springy_boots")


func activate_powerup(type: int) -> void:
	var dur: float = float(POWERUP_DURATIONS.get(type, 12.0))
	var hits: int = BUBBLE_SHIELD_MAX_HITS if type == TimedPowerup.BUBBLE_SHIELD else 0
	if type == TimedPowerup.STARLIGHT_RUSH:
		magic = max_magic
		magic_changed.emit(magic, max_magic)

	for entry in _active_powerups:
		if int(entry["type"]) == type:
			entry["time_left"] = dur
			entry["max_duration"] = dur
			entry["hits_left"] = hits
			entry["last_warn_sec"] = 4
			powerup_refreshed.emit(type, dur)
			return

	if _active_powerups.size() >= MAX_ACTIVE_POWERUPS:
		var lowest_idx := 0
		var lowest_time := float(_active_powerups[0]["time_left"])
		for i in range(1, _active_powerups.size()):
			var t := float(_active_powerups[i]["time_left"])
			if t < lowest_time:
				lowest_time = t
				lowest_idx = i
		var evicted_type := int(_active_powerups[lowest_idx]["type"])
		_active_powerups.remove_at(lowest_idx)
		powerup_ended.emit(evicted_type)

	_active_powerups.append({
		"type": type,
		"time_left": dur,
		"max_duration": dur,
		"hits_left": hits,
		"last_warn_sec": 4,
	})
	powerup_started.emit(type, dur)


func has_powerup(type: int) -> bool:
	for entry in _active_powerups:
		if int(entry["type"]) == type:
			return true
	return false


func get_powerup_time_left(type: int) -> float:
	for entry in _active_powerups:
		if int(entry["type"]) == type:
			return maxf(0.0, float(entry["time_left"]))
	return 0.0


func get_powerup_max_duration(type: int) -> float:
	for entry in _active_powerups:
		if int(entry["type"]) == type:
			return float(entry["max_duration"])
	return float(POWERUP_DURATIONS.get(type, 12.0))


func get_powerup_hits_left(type: int) -> int:
	for entry in _active_powerups:
		if int(entry["type"]) == type:
			return int(entry.get("hits_left", 0))
	return 0


func get_active_powerups() -> Array[Dictionary]:
	return _active_powerups.duplicate()


func consume_bubble_hit() -> int:
	for i in _active_powerups.size():
		if int(_active_powerups[i]["type"]) == TimedPowerup.BUBBLE_SHIELD:
			var next_hits := maxi(0, int(_active_powerups[i].get("hits_left", 1)) - 1)
			_active_powerups[i]["hits_left"] = next_hits
			powerup_hit_absorbed.emit(TimedPowerup.BUBBLE_SHIELD, next_hits)
			if next_hits <= 0:
				_active_powerups.remove_at(i)
				powerup_ended.emit(TimedPowerup.BUBBLE_SHIELD)
			return next_hits
	return -1


func clear_timed_powerups() -> void:
	if _active_powerups.is_empty():
		return
	var cleared := _active_powerups.duplicate()
	_active_powerups.clear()
	for entry in cleared:
		powerup_ended.emit(int(entry["type"]))


func collect_cube(screen_pos: Vector2 = Vector2.INF) -> void:
	cubes_collected += 1
	if cubes_collected >= cubes_required:
		has_main_star = true
	var slot_index: int = clampi(cubes_collected - 1, 0, maxi(cubes_required - 1, 0))
	if screen_pos != Vector2.INF:
		cube_freed_at_screen_pos.emit(screen_pos, slot_index, cubes_collected, cubes_required)
	cubes_changed.emit(cubes_collected, cubes_required)


func add_star(amount: int = 1, animate_hud: bool = false, screen_pos: Vector2 = Vector2.ZERO) -> void:
	stars_collected += amount
	if animate_hud:
		star_collected_at_screen_pos.emit(screen_pos, amount)
	else:
		stars_changed.emit(stars_collected)


func request_dialogue(speaker: String, lines: Array) -> void:
	dialogue_requested.emit(speaker, lines)


func set_dialogue_active(active: bool) -> void:
	dialogue_active = active
	dialogue_state_changed.emit(active)


func drain_magic(amount: float) -> bool:
	magic = maxf(0.0, magic - amount)
	magic_changed.emit(magic, max_magic)
	return magic > 0.0


func recharge_magic(amount: float) -> void:
	if magic < max_magic:
		magic = minf(max_magic, magic + amount)
		magic_changed.emit(magic, max_magic)


func add_magic(amount: float) -> void:
	magic = minf(max_magic, magic + amount)
	magic_changed.emit(magic, max_magic)


func trigger_hitstop(duration: float = 0.045) -> void:
	if _hitstop_active or duration <= 0.0:
		return
	_hitstop_active = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


func is_interact_just_pressed(player: Node = null) -> bool:
	if Input.is_action_just_pressed("interact"):
		return true
	if player != null and bool(player.get("is_flying")):
		return false
	return Input.is_action_just_pressed("move_up")


func set_rumble_enabled(enabled: bool) -> void:
	rumble_enabled = enabled
	save_controller_settings()


func save_controller_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controller", "rumble_enabled", rumble_enabled)
	cfg.save(CONTROLLER_SETTINGS_PATH)


func load_controller_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLLER_SETTINGS_PATH) == OK:
		rumble_enabled = bool(cfg.get_value("controller", "rumble_enabled", true))


func load_records() -> void:
	stage_records.clear()
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) != OK:
		return
	for sec in cfg.get_sections():
		stage_records[sec] = {
			"best_time": float(cfg.get_value(sec, "best_time", 9999.0)),
			"best_stars": int(cfg.get_value(sec, "best_stars", 0)),
			"no_damage_cleared": bool(cfg.get_value(sec, "no_damage_cleared", false)),
		}


func save_records() -> void:
	var cfg := ConfigFile.new()
	for sec in stage_records.keys():
		var entry: Dictionary = stage_records[sec]
		cfg.set_value(sec, "best_time", float(entry.get("best_time", 9999.0)))
		cfg.set_value(sec, "best_stars", int(entry.get("best_stars", 0)))
		cfg.set_value(sec, "no_damage_cleared", bool(entry.get("no_damage_cleared", false)))
	cfg.save(RECORDS_PATH)


func record_stage_clear(stage_key: String, stars: int, elapsed_sec: float) -> Dictionary:
	var prev: Dictionary = stage_records.get(stage_key, {})
	var prev_time: float = float(prev.get("best_time", 9999.0))
	var prev_stars: int = int(prev.get("best_stars", 0))
	var prev_nodmg: bool = bool(prev.get("no_damage_cleared", false))
	var is_new_time := elapsed_sec < prev_time
	var is_new_stars := stars > prev_stars
	var is_nodmg := stage_damage_taken == 0
	var next_time := minf(prev_time, elapsed_sec)
	var next_stars := maxi(prev_stars, stars)
	stage_records[stage_key] = {
		"best_time": next_time,
		"best_stars": next_stars,
		"no_damage_cleared": prev_nodmg or is_nodmg,
	}
	save_records()
	return {
		"new_best_time": is_new_time,
		"new_best_stars": is_new_stars,
		"no_damage": is_nodmg,
		"best_time": next_time,
		"best_stars": next_stars,
	}


func register_enemy_defeat(world_pos: Vector2, parent: Node, base_stars: int = 1) -> void:
	if is_demo_mode or parent == null:
		return
	combo_count = mini(combo_count + 1, 99)
	_combo_timer = COMBO_WINDOW
	combo_changed.emit(combo_count, _combo_timer, COMBO_WINDOW)

	var total_stars := base_stars + (1 if combo_count >= 3 else 0) + (1 if combo_count >= 5 else 0)
	for i in total_stars:
		var star := GOLDEN_STAR_SCENE.instantiate()
		star.global_position = world_pos + Vector2(0.0, -6.0)
		parent.call_deferred("add_child", star)
		var spread := lerpf(-68.0, 68.0, float(i) / float(maxi(1, total_stars - 1))) if total_stars > 1 else randf_range(-32.0, 32.0)
		star.call_deferred("launch", Vector2(spread, randf_range(-175.0, -135.0)))

	if combo_count >= 2:
		var col := Color(1.0, 0.42, 0.88, 1.0) if combo_count >= 5 else Color(1.0, 0.90, 0.30, 1.0)
		var popup := COMBAT_POPUP_SCENE.instantiate()
		popup.global_position = world_pos + Vector2(0.0, -28.0)
		parent.call_deferred("add_child", popup)
		popup.call_deferred("setup", "%dX COMBO!" % combo_count, col)
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("star_touch", 0.0, -2.0, minf(1.5, 1.0 + float(combo_count - 2) * 0.08))

	if health < max_health and randf() < 0.28:
		heal_player(1)
		var hp_popup := COMBAT_POPUP_SCENE.instantiate()
		hp_popup.global_position = world_pos + Vector2(0.0, -16.0)
		parent.call_deferred("add_child", hp_popup)
		hp_popup.call_deferred("setup", "♥ +1 HP!", Color(1.0, 0.48, 0.68, 1.0))


func rumble(weak: float = 0.4, strong: float = 0.6, duration: float = 0.15) -> void:
	if is_demo_mode or not rumble_enabled or duration <= 0.0:
		return
	var wb := get_node_or_null("/root/WiimoteBridge")
	if wb != null and wb.has_method("is_wiimote_connected") and wb.is_wiimote_connected():
		wb.pulse_rumble(duration)
		return
	for dev_id in Input.get_connected_joypads():
		Input.start_joy_vibration(dev_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)
