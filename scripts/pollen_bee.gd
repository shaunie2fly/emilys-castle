extends CharacterBody2D

signal defeated(bee_node: Node2D, defeat_pos: Vector2)
signal escaped(bee_node: Node2D)

enum State { HOVER, FLY, ATTACK_WINDUP, ATTACK_FIRE, STUNNED, HURT_DROP, DEFEAT }

const BEE_SHEET := "res://art/characters/Pollen_Bee_Normalized.png"
const BASE_SCALE := Vector2(0.125, 0.125)
const WINDUP_TIME := 0.32
const FIRE_ANIM_TIME := 0.18
const POLLEN_SPEED := 125.0

const POLLEN_PROJECTILE_SCENE := preload("res://scenes/items/pollen_projectile.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const POWERUP_PICKUP_SCENE := preload("res://scenes/items/powerup_pickup.tscn")

@export var max_hp: int = 1
@export var solo_hover_amplitude: float = 10.0
@export var solo_hover_speed: float = 3.0
@export var initial_direction: int = -1

var state: State = State.HOVER
var direction: int = -1
var hp: int = 1
var is_counterable: bool = false
var squadron_controlled: bool = false
var projectile_parent: Node = null

var _spawn_pos: Vector2
var _hover_time: float = 0.0
var _state_timer: float = 0.0
var _solo_attack_cd: float = 2.0
var _pending_target_pos: Vector2 = Vector2.ZERO
var _drop_phase: int = 0
var _drop_vel: Vector2 = Vector2.ZERO
var _flash_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var basket_tip: Marker2D = $BasketTip
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_spawn_pos = global_position
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "hover",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 10.0, "loop": true,
		},
		{
			"name": "fly",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [4, 5, 6, 7], "fps": 12.0, "loop": true,
		},
		{
			"name": "attack_windup",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [8], "fps": 8.0, "loop": false,
		},
		{
			"name": "attack_fire",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [9, 10], "fps": 12.0, "loop": false,
		},
		{
			"name": "hurt",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [12, 13], "fps": 12.0, "loop": false,
		},
		{
			"name": "tumble",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [14], "fps": 10.0, "loop": true,
		},
		{
			"name": "defeat",
			"texture_path": BEE_SHEET,
			"cols": 4, "rows": 4, "indices": [15], "fps": 8.0, "loop": false,
		},
	])
	_apply_direction(initial_direction if initial_direction != 0 else -1)
	_enter_state(State.FLY if squadron_controlled else State.HOVER)


func _physics_process(delta: float) -> void:
	if state == State.DEFEAT:
		return

	if state == State.HURT_DROP:
		_state_timer -= delta
		_drop_vel.y += 280.0 * delta
		global_position += _drop_vel * delta
		if _drop_phase == 0 and _state_timer <= 0.0:
			_drop_phase = 1
			_state_timer = 0.16
			_play_anim("tumble")
		elif _drop_phase == 1:
			sprite.rotation += delta * 10.0 * (-float(direction))
			if _state_timer <= 0.0:
				_enter_state(State.DEFEAT)
		return

	if state == State.STUNNED:
		_state_timer -= delta
		sprite.position.x = sin(_state_timer * 26.0) * 1.6
		if _state_timer <= 0.0:
			sprite.position.x = 0.0
			_enter_state(State.FLY if squadron_controlled else State.HOVER)
		return

	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		var pulse := 1.0 + 0.26 * (0.5 + 0.5 * sin(_state_timer * 30.0))
		sprite.modulate = Color(pulse, pulse * 0.94, 0.72, 1.0)
		if _state_timer <= 0.0:
			_enter_state(State.ATTACK_FIRE)
	elif state == State.ATTACK_FIRE:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_enter_state(State.FLY if squadron_controlled else State.HOVER)
	elif not squadron_controlled:
		_hover_time += delta
		global_position.y = _spawn_pos.y + sin(_hover_time * solo_hover_speed) * solo_hover_amplitude
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var dx := player.global_position.x - global_position.x
			if absf(dx) > 6.0:
				_apply_direction(1 if dx >= 0.0 else -1)
			_solo_attack_cd -= delta
			if _solo_attack_cd <= 0.0 and absf(dx) <= 170.0 and absf(player.global_position.y - global_position.y) <= 120.0:
				_solo_attack_cd = 2.4
				trigger_pollen_attack(player.global_position)

	if state in [State.HOVER, State.FLY, State.ATTACK_WINDUP, State.ATTACK_FIRE]:
		for body in hurtbox.get_overlapping_bodies():
			if body.has_method("take_damage"):
				body.take_damage(1, global_position.x, self)


func is_alive() -> bool:
	return state != State.HURT_DROP and state != State.DEFEAT


func set_flight_pose(world_pos: Vector2, vel: Vector2) -> void:
	if not is_alive():
		return
	global_position = world_pos
	if state != State.ATTACK_WINDUP and state != State.ATTACK_FIRE and absf(vel.x) > 1.5:
		_apply_direction(1 if vel.x >= 0.0 else -1)


func trigger_pollen_attack(target_pos: Vector2) -> bool:
	if not is_alive() or state in [State.ATTACK_WINDUP, State.ATTACK_FIRE, State.STUNNED]:
		return false
	_pending_target_pos = target_pos
	var dx := target_pos.x - global_position.x
	if absf(dx) > 4.0:
		_apply_direction(1 if dx >= 0.0 else -1)
	_enter_state(State.ATTACK_WINDUP)
	return true


func mark_escaped() -> void:
	if not is_alive():
		return
	escaped.emit(self)
	queue_free()


func _enter_state(new_state: State) -> void:
	state = new_state
	is_counterable = false
	sprite.scale = BASE_SCALE
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE

	match new_state:
		State.HOVER:
			_play_anim("hover")
		State.FLY:
			_play_anim("fly")
		State.ATTACK_WINDUP:
			_state_timer = WINDUP_TIME
			is_counterable = true
			_play_anim("attack_windup")
		State.ATTACK_FIRE:
			_state_timer = FIRE_ANIM_TIME
			_play_anim("attack_fire")
			_fire_pollen_projectile()
		State.STUNNED:
			_state_timer = 1.6
			_play_anim("hurt")
		State.HURT_DROP:
			remove_from_group("enemies")
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
			GameState.register_enemy_defeat(global_position, _spawn_parent(), 1)
			defeated.emit(self, global_position)
			_drop_phase = 0
			_state_timer = 0.14
			_drop_vel = Vector2(-float(direction) * 40.0, -55.0)
			_play_anim("hurt")
		State.DEFEAT:
			_play_sfx("monster_poof", 0.08, -2.0)
			_play_anim("defeat")
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(sprite, "scale", BASE_SCALE * 1.45, 0.24)
			tw.tween_property(sprite, "modulate:a", 0.0, 0.24)
			tw.chain().tween_callback(queue_free)


func _fire_pollen_projectile() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var launch_pos := basket_tip.global_position
	var to_target := _pending_target_pos - launch_pos
	if to_target.length_squared() < 4.0:
		to_target = Vector2(float(direction), 0.35)
	var dir_vec := to_target.normalized()
	# Slight upward compensation for gentle 110 px/s^2 pollen gravity
	var vel := Vector2(dir_vec.x * POLLEN_SPEED, dir_vec.y * POLLEN_SPEED - 24.0)
	var proj := POLLEN_PROJECTILE_SCENE.instantiate()
	proj.global_position = launch_pos
	proj.configure(vel, 1)
	parent.call_deferred("add_child", proj)
	_play_sfx("bee_pollen_shoot", 0.08)


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)


func _apply_direction(new_dir: int) -> void:
	direction = 1 if new_dir >= 0 else -1
	sprite.flip_h = direction < 0
	basket_tip.position.x = absf(basket_tip.position.x) * direction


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
	if not is_alive():
		return "ignored"

	var dmg: int = int(hit_info.get("damage", 1))
	var is_charged: bool = bool(hit_info.get("is_charged", false))

	if is_counterable:
		is_counterable = false
		hp -= (dmg + 1)
		_play_sfx("sparkle_counter")
		_flash_hit(Color(1.5, 1.4, 0.6, 1.0))
		_shake_camera(3.0 if is_charged else 2.5, 0.14)
		GameState.rumble(0.50, 0.80, 0.18)
		GameState.trigger_hitstop(0.075 if is_charged else 0.065)
		GameState.add_magic(25.0)
		_spawn_vfx("broom_sparkles", global_position, false, 0.15)
		_spawn_popup("COUNTER!", Color(1.0, 0.9, 0.25, 1.0))
		if hp <= 0:
			_spawn_counter_powerup_drop()
			_enter_state(State.HURT_DROP)
			return "counter_kill"
		_enter_state(State.STUNNED)
		return "countered"

	hp -= dmg
	if hp > 0:
		_play_sfx("monster_hit", 0.08)
	_flash_hit(Color(1.0, 0.25, 0.25, 1.0))
	_shake_camera(2.2 if is_charged else 1.2, 0.10 if is_charged else 0.07)
	GameState.trigger_hitstop(0.055 if is_charged else 0.035)
	_spawn_popup("%d!" % dmg, Color(1.0, 0.85, 0.25, 1.0) if is_charged else Color(1.0, 0.95, 0.75, 1.0))

	if hp <= 0:
		_enter_state(State.HURT_DROP)
		return "defeated"

	_enter_state(State.STUNNED)
	return "hit"


func apply_bubble_bounce(_from_x: float) -> void:
	if not is_alive():
		return
	hp -= 2
	_flash_hit(Color(0.75, 1.35, 1.5, 1.0))
	_spawn_vfx("broom_sparkles", global_position, false, 0.14)
	_spawn_popup("BOUNCE!", Color(0.65, 0.95, 1.0, 1.0))
	if hp <= 0:
		_enter_state(State.HURT_DROP)
		return
	_enter_state(State.STUNNED)


func _spawn_parent() -> Node:
	if projectile_parent != null and is_instance_valid(projectile_parent):
		return projectile_parent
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
	popup.global_position = global_position + Vector2(0.0, -18.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
