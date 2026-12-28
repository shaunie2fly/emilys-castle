extends CharacterBody2D

enum State { PATROL, IDLE_PAUSE, SNOWBALL_WINDUP, SNOWBALL_FIRE, STAGGER, DIZZY, DEFEAT }

const SHEET := "res://art/characters/Frosty_Snowman_Normalized.png"
const BASE_SCALE := Vector2(0.18, 0.18)
const GRAVITY := 720.0
const WINDUP_TIME := 0.40
const RECOVER_TIME := 0.24

const SNOWBALL_SCENE := preload("res://scenes/items/snowball_projectile.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const POWERUP_PICKUP_SCENE := preload("res://scenes/items/powerup_pickup.tscn")

@export var max_hp: int = 3
@export var walk_speed: float = 36.0
@export var detect_range: float = 150.0
@export var attack_cooldown: float = 2.5
@export var initial_direction: int = -1

var state: State = State.PATROL
var direction: int = -1
var hp: int = 3
var is_counterable: bool = false

var _cooldown_timer: float = 0.0
var _state_timer: float = 0.0
var _pause_cd: float = 3.0
var _fire_phase: int = 0
var _dizzy_timer: float = 0.0
var _dizzy_time: float = 0.0
var _flash_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var throw_tip: Marker2D = $ThrowTip
@onready var dizzy_stars: Node2D = $DizzyStars
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var floor_check: RayCast2D = $FloorCheck
@onready var wall_check: RayCast2D = $WallCheck
@onready var hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{ "name": "idle", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 6.0, "loop": true },
		{ "name": "walk", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [4, 5, 6, 7], "fps": 9.0, "loop": true },
		{ "name": "attack_windup", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [8], "fps": 8.0, "loop": false },
		{ "name": "attack_fire", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [9, 10], "fps": 12.0, "loop": false },
		{ "name": "attack_recover", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [11], "fps": 10.0, "loop": false },
		{ "name": "hurt", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [12], "fps": 10.0, "loop": false },
		{ "name": "dizzy", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [13, 14], "fps": 8.0, "loop": true },
		{ "name": "defeat", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [15], "fps": 8.0, "loop": false },
	])
	_apply_direction(initial_direction if initial_direction != 0 else -1)
	_enter_state(State.PATROL)


func _physics_process(delta: float) -> void:
	if state == State.DEFEAT:
		return
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	match state:
		State.PATROL:
			velocity.x = direction * walk_speed
			move_and_slide()
			if is_on_floor():
				if is_on_wall() or wall_check.is_colliding() or not floor_check.is_colliding():
					_apply_direction(-direction)
				elif _try_start_throw():
					return
				else:
					_pause_cd -= delta
					if _pause_cd <= 0.0:
						_pause_cd = randf_range(2.8, 4.4)
						_enter_state(State.IDLE_PAUSE)
		State.IDLE_PAUSE:
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			move_and_slide()
			_state_timer -= delta
			if _try_start_throw():
				return
			if _state_timer <= 0.0:
				_enter_state(State.PATROL)
		State.SNOWBALL_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			var pulse := 1.0 + 0.25 * (0.5 + 0.5 * sin(_state_timer * 28.0))
			sprite.modulate = Color(pulse * 0.88, pulse * 0.96, pulse * 1.12, 1.0)
			if _state_timer <= 0.0:
				_enter_state(State.SNOWBALL_FIRE)
		State.SNOWBALL_FIRE:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			if _fire_phase == 0 and _state_timer <= 0.0:
				_fire_phase = 1
				_state_timer = RECOVER_TIME
				_play_anim("attack_recover")
			elif _fire_phase == 1 and _state_timer <= 0.0:
				_cooldown_timer = attack_cooldown
				_enter_state(State.PATROL)
		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			move_and_slide()
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(State.PATROL)
		State.DIZZY:
			_dizzy_timer -= delta
			_dizzy_time += delta
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			move_and_slide()
			sprite.position.x = sin(_dizzy_time * 24.0) * 1.5
			dizzy_stars.visible = true
			dizzy_stars.get_node("StarA").position = Vector2(cos(_dizzy_time * 5.0) * 8.0, sin(_dizzy_time * 5.0) * 2.5)
			dizzy_stars.get_node("StarB").position = Vector2(-cos(_dizzy_time * 5.0) * 8.0, -sin(_dizzy_time * 5.0) * 2.5)
			if _dizzy_timer <= 0.0:
				sprite.position.x = 0.0
				dizzy_stars.visible = false
				_enter_state(State.PATROL)

	if hurtbox.monitoring and state in [State.PATROL, State.IDLE_PAUSE, State.SNOWBALL_WINDUP, State.SNOWBALL_FIRE]:
		for body in hurtbox.get_overlapping_bodies():
			if body.has_method("take_damage"):
				body.take_damage(1, global_position.x, self)


func _try_start_throw() -> bool:
	if _cooldown_timer > 0.0:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return false
	var dx := player.global_position.x - global_position.x
	var dy := absf(player.global_position.y - global_position.y)
	if absf(dx) <= detect_range and absf(dx) >= 16.0 and dy < 52.0:
		_apply_direction(1 if dx >= 0.0 else -1)
		_enter_state(State.SNOWBALL_WINDUP)
		return true
	return false


func _enter_state(new_state: State) -> void:
	state = new_state
	is_counterable = false
	sprite.scale = BASE_SCALE
	sprite.position.x = 0.0
	sprite.modulate = Color.WHITE
	dizzy_stars.visible = false

	match new_state:
		State.PATROL: _play_anim("walk")
		State.IDLE_PAUSE:
			_state_timer = randf_range(0.6, 1.0)
			_play_anim("idle")
		State.SNOWBALL_WINDUP:
			_state_timer = WINDUP_TIME
			is_counterable = true
			sprite.scale = Vector2(BASE_SCALE.x * 1.14, BASE_SCALE.y * 0.88)
			_play_sfx("monster_telegraph", 0.06)
			_play_anim("attack_windup")
		State.SNOWBALL_FIRE:
			_fire_phase = 0
			_state_timer = 0.18
			sprite.scale = Vector2(BASE_SCALE.x * 0.90, BASE_SCALE.y * 1.14)
			_play_anim("attack_fire")
			_fire_snowball()
		State.STAGGER:
			_state_timer = 0.28
			_play_anim("hurt")
		State.DIZZY:
			_dizzy_time = 0.0
			dizzy_stars.visible = true
			_play_anim("dizzy")
		State.DEFEAT:
			remove_from_group("enemies")
			_play_sfx("monster_poof", 0.06)
			GameState.register_enemy_defeat(global_position, _spawn_parent(), 2)
			velocity = Vector2.ZERO
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
			_play_anim("defeat")
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(sprite, "scale", BASE_SCALE * 1.45, 0.35)
			tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
			tw.chain().tween_callback(queue_free)


func _fire_snowball() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var origin := throw_tip.global_position
	var vx := float(direction) * 145.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		var dx := player.global_position.x - origin.x
		if absf(dx) > 12.0:
			vx = clampf(dx * 1.15, -185.0, 185.0)
			if absf(vx) < 105.0:
				vx = float(direction) * 105.0
	var proj := SNOWBALL_SCENE.instantiate()
	proj.global_position = origin
	proj.configure(Vector2(vx, -80.0), 1)
	parent.call_deferred("add_child", proj)
	_play_sfx("snowball_throw", 0.06)


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.offset.y = 0.0 if anim_name == "defeat" else -19.0


func _apply_direction(new_dir: int) -> void:
	direction = 1 if new_dir >= 0 else -1
	sprite.flip_h = direction < 0
	throw_tip.position.x = absf(throw_tip.position.x) * direction
	floor_check.position.x = 13.0 * direction
	wall_check.target_position.x = 15.0 * direction
	floor_check.force_raycast_update()
	wall_check.force_raycast_update()


func take_damage(amount: int = 1) -> void:
	take_hit(amount, global_position.x + float(direction))


func take_hit(hit_or_dmg: Variant = 1, from_x: float = 0.0) -> String:
	if hit_or_dmg is Dictionary:
		return take_hit_info(hit_or_dmg)
	var dir_x := signf(global_position.x - from_x)
	if is_zero_approx(dir_x):
		dir_x = -float(direction)
	return take_hit_info({
		"damage": int(hit_or_dmg),
		"direction": Vector2(dir_x, 0.0),
		"is_charged": false,
		"breaks_guard": false,
		"source_pos": Vector2(from_x, global_position.y),
	})


func take_hit_info(hit_info: Dictionary) -> String:
	if state == State.DEFEAT:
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
		_shake_camera(3.0, 0.14)
		GameState.rumble(0.50, 0.80, 0.18)
		GameState.trigger_hitstop(0.065)
		GameState.add_magic(25.0)
		_spawn_vfx("broom_sparkles", global_position + Vector2(0.0, -6.0), false, 0.16)
		_spawn_popup("COUNTER!", Color(1.0, 0.9, 0.25, 1.0))
		if hp <= 0:
			_spawn_counter_powerup_drop()
			_enter_state(State.DEFEAT)
			return "counter_kill"
		velocity = Vector2(push_dir * 130.0, -65.0)
		_dizzy_timer = 2.0
		_enter_state(State.DIZZY)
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
	velocity = Vector2(push_dir * 95.0, -45.0)
	_enter_state(State.STAGGER)
	return "hit"


func apply_bubble_bounce(from_x: float) -> void:
	if state == State.DEFEAT:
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
	velocity = Vector2(push_dir * 165.0, -80.0)
	_dizzy_timer = 0.8
	_enter_state(State.DIZZY)


func _spawn_parent() -> Node:
	return get_parent() if get_parent() else get_tree().current_scene


func _spawn_counter_powerup_drop() -> void:
	if GameState.is_demo_mode or randf() >= 0.25:
		return
	var parent := _spawn_parent()
	if parent == null:
		return
	var pu := POWERUP_PICKUP_SCENE.instantiate()
	pu.powerup_type = randi() % 4
	pu.global_position = global_position + Vector2(0.0, -8.0)
	parent.call_deferred("add_child", pu)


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
	popup.global_position = global_position + Vector2(0.0, -22.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
