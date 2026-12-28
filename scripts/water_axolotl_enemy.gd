extends CharacterBody2D

enum TwinType { AXLE = 0, ROSE = 1 }
enum State {
	SUBMERGED,
	TELEGRAPH_BUBBLES,
	LEAP_OUT,
	AIR_HOVER,
	ATTACK_WINDUP,
	ATTACK_FIRE,
	DIVE_RETURN,
	STAGGER,
	DIZZY,
	DEFEAT,
}

const AXLE_SHEET := "res://art/characters/Axle_And_Fif_Normalized.png"
const ROSE_SHEET := "res://art/characters/Rose_Normalized.png"
const BASE_SCALE := Vector2(0.145, 0.145)

const TELEGRAPH_TIME := 0.55
const LEAP_TIME := 0.38
const PRE_SHOT_HOVER := 0.45
const WINDUP_TIME := 0.38
const FIRE_TIME := 0.18
const FOLLOW_TIME := 0.22
const DIVE_TIME := 0.36

const STINKY_FISH_SCENE := preload("res://scenes/items/stinky_fish_projectile.tscn")
const ROSE_PROJECTILE_SCENE := preload("res://scenes/items/rose_projectile.tscn")
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export_enum("Axle", "Rose") var twin_type: int = TwinType.AXLE
@export var max_hp: int = 2
@export var water_surface_y: float = 0.0
@export var leap_height: float = 54.0
@export var hover_duration: float = 1.15
@export var submerge_cooldown: float = 2.4
@export var start_delay_offset: float = 0.0
@export var horizontal_swim_span: float = 48.0
@export var trigger_range: float = 170.0

var state: State = State.SUBMERGED
var direction: int = 1
var hp: int = 2
var is_counterable: bool = false

var _spawn_pos: Vector2 = Vector2.ZERO
var _surface_y: float = 0.0
var _submerge_timer: float = 0.0
var _swim_time: float = 0.0
var _state_timer: float = 0.0
var _phase_progress: float = 0.0
var _dive_start_y: float = 0.0
var _hover_base_y: float = 0.0
var _hover_bob_time: float = 0.0
var _bubble_emit_timer: float = 0.0
var _has_fired: bool = false
var _fire_phase: int = 0
var _defeat_phase: int = 0
var _dizzy_time: float = 0.0
var _stagger_vel: Vector2 = Vector2.ZERO
var _flash_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shot_origin: Marker2D = $ShotOrigin
@onready var dizzy_stars: Node2D = $DizzyStars
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	hp = max_hp
	_spawn_pos = global_position
	_surface_y = global_position.y if water_surface_y <= 0.0 else water_surface_y
	_hover_base_y = _surface_y - leap_height

	var sheet := ROSE_SHEET if twin_type == TwinType.ROSE else AXLE_SHEET
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "leap_out",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 10.0, "loop": false,
		},
		{
			"name": "air_hover",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [4, 5, 6, 7], "fps": 10.0, "loop": true,
		},
		{
			"name": "attack_windup",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [8], "fps": 8.0, "loop": false,
		},
		{
			"name": "attack_fire",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [9, 10], "fps": 12.0, "loop": false,
		},
		{
			"name": "attack_follow",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [11], "fps": 10.0, "loop": false,
		},
		{
			"name": "hurt",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [12], "fps": 10.0, "loop": false,
		},
		{
			"name": "tumble",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [13, 14], "fps": 10.0, "loop": true,
		},
		{
			"name": "defeat",
			"texture_path": sheet,
			"cols": 4, "rows": 4, "indices": [15], "fps": 8.0, "loop": false,
		},
	])

	_enter_state(State.SUBMERGED)
	_submerge_timer = 0.35 + maxf(0.0, start_delay_offset)


func _physics_process(delta: float) -> void:
	if state == State.DEFEAT:
		if _defeat_phase == 0:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_defeat_phase = 1
				_play_sfx("monster_poof", 0.06)
				_play_anim("defeat")
				var tw := create_tween()
				tw.set_parallel(true)
				tw.tween_property(sprite, "scale", BASE_SCALE * 1.48, 0.35)
				tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
				tw.chain().tween_callback(queue_free)
		return

	match state:
		State.SUBMERGED:
			_swim_time += delta
			if horizontal_swim_span > 1.0:
				global_position.x = _spawn_pos.x + sin(_swim_time * 1.2 + start_delay_offset) * (horizontal_swim_span * 0.5)
			global_position.y = _surface_y + 10.0
			_submerge_timer = maxf(0.0, _submerge_timer - delta)
			if _submerge_timer <= 0.0 and _is_player_in_trigger_range():
				_enter_state(State.TELEGRAPH_BUBBLES)

		State.TELEGRAPH_BUBBLES:
			_state_timer -= delta
			_bubble_emit_timer -= delta
			if _bubble_emit_timer <= 0.0:
				_bubble_emit_timer = 0.12
				_spawn_water_bubbles(3, false)
			if _state_timer <= 0.0:
				_enter_state(State.LEAP_OUT)

		State.LEAP_OUT:
			_phase_progress = minf(1.0, _phase_progress + delta / LEAP_TIME)
			var eased := 1.0 - pow(1.0 - _phase_progress, 3.0)
			global_position.y = lerpf(_surface_y + 6.0, _hover_base_y, eased)
			if _phase_progress >= 0.25 and z_index < 0:
				z_index = 0
			_face_player()
			if _phase_progress >= 1.0:
				_enter_state(State.AIR_HOVER)

		State.AIR_HOVER:
			_hover_bob_time += delta
			_state_timer -= delta
			global_position.y = _hover_base_y + sin(_hover_bob_time * 4.2) * 3.5
			_face_player()
			if _state_timer <= 0.0:
				if not _has_fired:
					_enter_state(State.ATTACK_WINDUP)
				else:
					_enter_state(State.DIVE_RETURN)

		State.ATTACK_WINDUP:
			_hover_bob_time += delta
			_state_timer -= delta
			global_position.y = _hover_base_y + sin(_hover_bob_time * 4.2) * 2.5
			var pulse := 1.0 + 0.28 * (0.5 + 0.5 * sin(_state_timer * 28.0))
			var tint := Color(1.05, 0.86, 1.05, 1.0) if twin_type == TwinType.ROSE else Color(0.95, 1.08, 0.92, 1.0)
			sprite.modulate = Color(tint.r * pulse, tint.g * pulse, tint.b * pulse, 1.0)
			if _state_timer <= 0.0:
				_enter_state(State.ATTACK_FIRE)

		State.ATTACK_FIRE:
			_hover_bob_time += delta
			_state_timer -= delta
			global_position.y = _hover_base_y + sin(_hover_bob_time * 4.2) * 2.0
			if _fire_phase == 0 and _state_timer <= 0.0:
				_fire_phase = 1
				_state_timer = FOLLOW_TIME
				_play_anim("attack_follow")
			elif _fire_phase == 1 and _state_timer <= 0.0:
				_has_fired = true
				_enter_state(State.AIR_HOVER)

		State.DIVE_RETURN:
			_phase_progress = minf(1.0, _phase_progress + delta / DIVE_TIME)
			var eased := _phase_progress * _phase_progress
			global_position.y = lerpf(_dive_start_y, _surface_y + 6.0, eased)
			if _phase_progress >= 0.72 and z_index >= 0:
				z_index = -3
			if _phase_progress >= 1.0:
				_spawn_water_bubbles(6, true)
				_play_sfx("water_splash_in", 0.06, -2.0)
				_enter_state(State.SUBMERGED)

		State.STAGGER:
			_state_timer -= delta
			global_position += _stagger_vel * delta
			_stagger_vel = _stagger_vel.move_toward(Vector2.ZERO, 240.0 * delta)
			global_position.y = minf(global_position.y, _surface_y - 10.0)
			if _state_timer <= 0.0:
				if _has_fired:
					_enter_state(State.DIVE_RETURN)
				else:
					_enter_state(State.AIR_HOVER)

		State.DIZZY:
			_state_timer -= delta
			_dizzy_time += delta
			global_position += _stagger_vel * delta
			_stagger_vel = _stagger_vel.move_toward(Vector2.ZERO, 260.0 * delta)
			global_position.y = minf(global_position.y, _surface_y - 10.0)
			sprite.position.x = sin(_dizzy_time * 24.0) * 1.5
			dizzy_stars.visible = true
			dizzy_stars.get_node("StarA").position = Vector2(cos(_dizzy_time * 5.0) * 8.0, sin(_dizzy_time * 5.0) * 2.5)
			dizzy_stars.get_node("StarB").position = Vector2(-cos(_dizzy_time * 5.0) * 8.0, -sin(_dizzy_time * 5.0) * 2.5)
			if _state_timer <= 0.0:
				sprite.position.x = 0.0
				dizzy_stars.visible = false
				_enter_state(State.DIVE_RETURN)

	if hurtbox.monitoring and state in [State.LEAP_OUT, State.AIR_HOVER, State.ATTACK_WINDUP, State.ATTACK_FIRE, State.DIVE_RETURN]:
		for body in hurtbox.get_overlapping_bodies():
			if body.has_method("take_damage"):
				body.take_damage(1, global_position.x, self)


func _is_player_in_trigger_range() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return false
	return absf(player.global_position.x - global_position.x) <= trigger_range


func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dx := player.global_position.x - global_position.x
	if absf(dx) > 4.0:
		_apply_direction(1 if dx >= 0.0 else -1)


func _apply_direction(new_dir: int) -> void:
	direction = 1 if new_dir >= 0 else -1
	sprite.flip_h = direction < 0
	shot_origin.position.x = absf(shot_origin.position.x) * direction


func _enter_state(new_state: State) -> void:
	state = new_state
	is_counterable = false
	sprite.scale = BASE_SCALE
	sprite.position = Vector2.ZERO
	sprite.modulate = Color.WHITE
	dizzy_stars.visible = false

	match new_state:
		State.SUBMERGED:
			visible = false
			z_index = -3
			_has_fired = false
			_submerge_timer = submerge_cooldown
			remove_from_group("enemies")
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
		State.TELEGRAPH_BUBBLES:
			visible = false
			z_index = -3
			_state_timer = TELEGRAPH_TIME
			_bubble_emit_timer = 0.0
		State.LEAP_OUT:
			visible = true
			z_index = -3
			_has_fired = false
			_phase_progress = 0.0
			global_position.y = _surface_y + 6.0
			add_to_group("enemies")
			collision_shape.set_deferred("disabled", false)
			hurtbox.set_deferred("monitoring", true)
			_face_player()
			_play_anim("leap_out")
			_play_sfx("water_leap", 0.06, -1.0)
			_spawn_water_bubbles(6, true)
		State.AIR_HOVER:
			z_index = 0
			_hover_bob_time = 0.0
			_state_timer = maxf(0.45, hover_duration - PRE_SHOT_HOVER) if _has_fired else PRE_SHOT_HOVER
			_play_anim("air_hover")
		State.ATTACK_WINDUP:
			_state_timer = WINDUP_TIME
			is_counterable = true
			_play_sfx("monster_telegraph", 0.06)
			_play_anim("attack_windup")
		State.ATTACK_FIRE:
			_fire_phase = 0
			_state_timer = FIRE_TIME
			_play_anim("attack_fire")
			_fire_signature_shot()
		State.DIVE_RETURN:
			_phase_progress = 0.0
			_dive_start_y = global_position.y
			_play_anim("leap_out")
		State.STAGGER:
			_state_timer = 0.24
			_play_anim("hurt")
		State.DIZZY:
			_dizzy_time = 0.0
			dizzy_stars.visible = true
			_play_anim("tumble")
		State.DEFEAT:
			remove_from_group("enemies")
			GameState.register_enemy_defeat(global_position, _spawn_parent(), 2)
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
			_defeat_phase = 0
			_state_timer = 0.10
			_play_anim("hurt")


func _fire_signature_shot() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var origin := shot_origin.global_position
	var player := get_tree().get_first_node_in_group("player") as Node2D

	if twin_type == TwinType.AXLE:
		var fish := STINKY_FISH_SCENE.instantiate()
		fish.global_position = origin
		var vx := float(direction) * 130.0
		if player != null:
			var dx := player.global_position.x - origin.x
			if absf(dx) > 16.0:
				vx = clampf(dx * 1.15, -165.0, 165.0)
				if absf(vx) < 95.0:
					vx = float(direction) * 115.0
		fish.configure(Vector2(vx, -55.0))
		parent.call_deferred("add_child", fish)
		_play_sfx("honey_shoot", 0.08, -2.0)
	else:
		var rose := ROSE_PROJECTILE_SCENE.instantiate()
		rose.global_position = origin
		var dir_vec := Vector2(float(direction), 0.15)
		if player != null:
			var to_p := (player.global_position + Vector2(0.0, -4.0)) - origin
			if to_p.length_squared() > 16.0:
				dir_vec = to_p.normalized()
		rose.configure(dir_vec, 1)
		parent.call_deferred("add_child", rose)
		_play_sfx("rose_shot", 0.06, -1.0)


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)


func take_damage(amount: int = 1) -> void:
	take_hit(amount, global_position.x + float(direction))


func take_hit(hit_or_dmg: Variant = 1, from_x: float = 0.0) -> String:
	if hit_or_dmg is Dictionary:
		return take_hit_info(hit_or_dmg)
	var dmg: int = int(hit_or_dmg)
	var dir_x := signf(global_position.x - from_x)
	if is_zero_approx(dir_x):
		dir_x = -float(direction)
	return take_hit_info({
		"damage": dmg,
		"direction": Vector2(dir_x, 0.0),
		"is_charged": false,
		"breaks_guard": false,
		"source_pos": Vector2(from_x, global_position.y),
	})


func take_hit_info(hit_info: Dictionary) -> String:
	if state in [State.DEFEAT, State.SUBMERGED, State.TELEGRAPH_BUBBLES]:
		return "ignored"

	var dmg: int = int(hit_info.get("damage", 1))
	var hit_dir: Vector2 = hit_info.get("direction", Vector2(-direction, 0.0))
	var is_charged: bool = bool(hit_info.get("is_charged", false))
	var push_dir := signf(hit_dir.x)
	if is_zero_approx(push_dir):
		push_dir = -float(direction)

	if is_counterable:
		is_counterable = false
		hp -= (dmg + 1)
		_play_sfx("sparkle_counter")
		_flash_hit(Color(1.5, 1.4, 0.6, 1.0))
		_shake_camera(3.2 if is_charged else 2.8, 0.14)
		GameState.rumble(0.50, 0.80, 0.18)
		GameState.trigger_hitstop(0.075 if is_charged else 0.065)
		GameState.add_magic(25.0)
		_spawn_vfx("broom_sparkles", global_position, false, 0.16)
		_spawn_popup("COUNTER!", Color(1.0, 0.9, 0.25, 1.0))
		if hp <= 0:
			_spawn_counter_bonus_star()
			_enter_state(State.DEFEAT)
			return "counter_kill"
		_stagger_vel = Vector2(push_dir * 95.0, -35.0)
		_enter_state(State.DIZZY)
		_state_timer = 1.8
		return "countered"

	hp -= dmg
	if hp > 0:
		_play_sfx("monster_hit", 0.08)
	_flash_hit(Color(1.0, 0.25, 0.25, 1.0))
	_shake_camera(2.4 if is_charged else 1.4, 0.12 if is_charged else 0.08)
	GameState.trigger_hitstop(0.075 if is_charged else 0.04)
	_spawn_popup("%d!" % dmg, Color(1.0, 0.85, 0.25, 1.0) if is_charged else Color(1.0, 0.95, 0.75, 1.0))

	if hp <= 0:
		_enter_state(State.DEFEAT)
		return "defeated"

	_stagger_vel = Vector2(push_dir * 75.0, -28.0)
	_enter_state(State.STAGGER)
	return "hit"


func apply_bubble_bounce(from_x: float) -> void:
	if state in [State.DEFEAT, State.SUBMERGED, State.TELEGRAPH_BUBBLES]:
		return
	var push_dir := signf(global_position.x - from_x)
	if is_zero_approx(push_dir):
		push_dir = -float(direction)
	hp -= 2
	_flash_hit(Color(0.75, 1.35, 1.5, 1.0))
	_spawn_vfx("broom_sparkles", global_position, false, 0.14)
	_spawn_popup("BOUNCE!", Color(0.65, 0.95, 1.0, 1.0))
	if hp <= 0:
		_enter_state(State.DEFEAT)
		return
	_stagger_vel = Vector2(push_dir * 120.0, -45.0)
	_enter_state(State.DIZZY)
	_state_timer = 0.8


func _spawn_water_bubbles(count: int, splash_arc: bool) -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	for i in count:
		var drop := Polygon2D.new()
		drop.z_index = -1
		drop.color = Color(0.78, 0.96, 1.0, 0.95) if (i % 2 == 0) else Color(0.36, 0.82, 0.98, 0.92)
		var r := 2.0 if splash_arc else 1.6
		drop.polygon = PackedVector2Array([-r, 0.0, 0.0, -r, r, 0.0, 0.0, r])
		drop.global_position = Vector2(global_position.x + randf_range(-10.0, 10.0), _surface_y + randf_range(-2.0, 2.0))
		var target := drop.global_position + (
			Vector2(randf_range(-18.0, 18.0), randf_range(-22.0, -8.0))
			if splash_arc else
			Vector2(randf_range(-4.0, 4.0), randf_range(-14.0, -7.0))
		)
		var dur := 0.34 if splash_arc else 0.42
		drop.tree_entered.connect(func() -> void:
			var tw := drop.create_tween()
			tw.set_parallel(true)
			tw.tween_property(drop, "global_position", target, dur).set_ease(Tween.EASE_OUT)
			tw.tween_property(drop, "modulate:a", 0.0, dur)
			tw.chain().tween_callback(drop.queue_free)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", drop)


func _spawn_counter_bonus_star() -> void:
	if GameState.is_demo_mode:
		return
	var parent := _spawn_parent()
	if parent == null:
		return
	var star := GOLDEN_STAR_SCENE.instantiate()
	star.global_position = global_position
	parent.call_deferred("add_child", star)
	star.call_deferred("launch", Vector2(randf_range(-45.0, 45.0), -145.0))


func _spawn_parent() -> Node:
	return get_parent() if get_parent() else get_tree().current_scene


func _flash_hit(flash_color: Color) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.14)


func _shake_camera(intensity: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("main_camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)


func _spawn_vfx(anim_name: String, world_pos: Vector2, flip_left: bool = false, vfx_scale: float = 0.14) -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = world_pos
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", anim_name, flip_left, vfx_scale)


func _spawn_popup(text: String, color: Color) -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0.0, -20.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
