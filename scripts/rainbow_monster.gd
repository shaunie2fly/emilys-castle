extends CharacterBody2D

enum State { PATROL, LUNGE_ATTACK, DIZZY, STAGGER, DEFEAT }
enum Variant { PATROL = 0, HOPPER = 1, GUARD = 2, SKY_DRIFTER = 3 }

const BASE_SCALE := Vector2(0.135, 0.135)
const SPEED := 45.0
const GRAVITY := 720.0
const LUNGE_RANGE_X := 60.0
const LUNGE_RANGE_Y := 24.0
const LUNGE_COOLDOWN_TIME := 1.6
const LUNGE_WINDUP_TIME := 0.38
const LUNGE_SNAP_TIME := 0.22

const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const POWERUP_PICKUP_SCENE := preload("res://scenes/items/powerup_pickup.tscn")

const ANIM_OFFSETS := {
	"walk": -22.0,
	"lunge_windup": -35.0,
	"lunge_snap": -35.0,
	"hit_stagger": -23.0,
	"dizzy": -23.0,
	"defeat_poof": -28.0,
}

@export_enum("Patrol", "Hopper", "Guard", "SkyDrifter") var variant: int = Variant.PATROL
@export var initial_direction: int = 1
@export var hover_range: float = 96.0

var state: State = State.PATROL
var direction: int = 1
var hp: int = 3
var max_hp: int = 3
var is_counterable: bool = false
var is_guarding: bool = false

var _base_tint: Color = Color.WHITE
var _lunge_cooldown: float = 0.0
var _lunge_phase: int = 0
var _lunge_timer: float = 0.0
var _dizzy_timer: float = 0.0
var _dizzy_time: float = 0.0
var _guard_broken_timer: float = 0.0
var _hop_timer: float = 0.35
var _hop_in_air: bool = false
var _hover_time: float = 0.0
var _drift_sparkle_timer: float = 0.25
var _spawn_pos: Vector2
var _flash_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var guard_shield: Polygon2D = $GuardShield
@onready var dizzy_stars: Node2D = $DizzyStars
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var floor_check: RayCast2D = $FloorCheck
@onready var wall_check: RayCast2D = $WallCheck
@onready var hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	add_to_group("enemies")
	_spawn_pos = global_position
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "walk",
			"texture_path": "res://art/characters/Rainbow_Monster_Spritesheet.png",
			"cols": 4, "rows": 4, "row": 2, "fps": 8.0, "loop": true,
		},
		{
			"name": "lunge_windup",
			"texture_path": "res://art/characters/Rainbow_Monster_Action_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [4, 5], "fps": 8.0, "loop": true,
		},
		{
			"name": "lunge_snap",
			"texture_path": "res://art/characters/Rainbow_Monster_Action_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [6, 7], "fps": 12.0, "loop": false,
		},
		{
			"name": "hit_stagger",
			"texture_path": "res://art/characters/Rainbow_Monster_Action_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [8, 9, 10, 11], "fps": 14.0, "loop": false,
		},
		{
			"name": "dizzy",
			"texture_path": "res://art/characters/Rainbow_Monster_Action_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [11], "fps": 6.0, "loop": true,
		},
		{
			"name": "defeat_poof",
			"texture_path": "res://art/characters/Rainbow_Monster_Action_Spritesheet.png",
			"cols": 4, "rows": 4, "indices": [12, 13, 14, 15], "fps": 12.0, "loop": false,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)

	match variant:
		Variant.HOPPER:
			max_hp = 3
			_base_tint = Color(1.08, 0.96, 0.85, 1.0)
		Variant.GUARD:
			max_hp = 4
			is_guarding = true
			_base_tint = Color(0.88, 0.94, 1.12, 1.0)
		Variant.SKY_DRIFTER:
			max_hp = 2
			_base_tint = Color(0.9, 0.96, 1.15, 1.0)
		_:
			max_hp = 3
			_base_tint = Color.WHITE

	hp = max_hp
	sprite.modulate = _base_tint
	_apply_direction(initial_direction if initial_direction != 0 else 1)
	_enter_state(State.PATROL)


func _physics_process(delta: float) -> void:
	if state == State.DEFEAT:
		return

	if _lunge_cooldown > 0.0:
		_lunge_cooldown = maxf(0.0, _lunge_cooldown - delta)

	if variant == Variant.GUARD and not is_guarding and _guard_broken_timer > 0.0:
		_guard_broken_timer = maxf(0.0, _guard_broken_timer - delta)
		if _guard_broken_timer <= 0.0 and state != State.DIZZY:
			is_guarding = true

	if variant != Variant.SKY_DRIFTER and not is_on_floor():
		velocity.y += GRAVITY * delta

	match state:
		State.PATROL:
			_process_patrol(delta)

		State.LUNGE_ATTACK:
			_lunge_timer -= delta
			if _lunge_phase == 0:
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				var pulse := 1.0 + 0.28 * (0.5 + 0.5 * sin(_lunge_timer * 28.0))
				sprite.modulate = Color(_base_tint.r * pulse, _base_tint.g * pulse, _base_tint.b * 0.95, 1.0)
				if _lunge_timer <= 0.0:
					_lunge_phase = 1
					_lunge_timer = LUNGE_SNAP_TIME
					is_counterable = false
					sprite.modulate = _base_tint
					_play_anim("lunge_snap")
					velocity = Vector2(direction * 140.0, -105.0)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 180.0 * delta)
				if _lunge_timer <= 0.0:
					_lunge_cooldown = LUNGE_COOLDOWN_TIME
					_enter_state(State.PATROL)
			move_and_slide()

		State.DIZZY:
			_dizzy_timer -= delta
			_dizzy_time += delta
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			sprite.position.x = sin(_dizzy_time * 24.0) * 1.5
			dizzy_stars.visible = true
			dizzy_stars.get_node("StarA").position = Vector2(cos(_dizzy_time * 5.0) * 8.0, sin(_dizzy_time * 5.0) * 2.5)
			dizzy_stars.get_node("StarB").position = Vector2(-cos(_dizzy_time * 5.0) * 8.0, -sin(_dizzy_time * 5.0) * 2.5)
			move_and_slide()
			if _dizzy_timer <= 0.0:
				sprite.position.x = 0.0
				dizzy_stars.visible = false
				if variant == Variant.GUARD and _guard_broken_timer <= 0.0:
					is_guarding = true
				_enter_state(State.PATROL)

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 280.0 * delta)
			if variant == Variant.SKY_DRIFTER:
				velocity.y = move_toward(velocity.y, 0.0, 280.0 * delta)
			move_and_slide()

	guard_shield.visible = (variant == Variant.GUARD and is_guarding and state != State.DIZZY and state != State.DEFEAT)
	if guard_shield.visible:
		guard_shield.position.x = 10.0 * direction

	if state in [State.PATROL, State.LUNGE_ATTACK]:
		for body in hurtbox.get_overlapping_bodies():
			if body.has_method("take_damage"):
				body.take_damage(1, global_position.x, self)


func _process_patrol(delta: float) -> void:
	match variant:
		Variant.HOPPER:
			if is_on_floor():
				if _hop_in_air:
					_hop_in_air = false
					sprite.scale = BASE_SCALE
					_spawn_vfx("land_dust", global_position + Vector2(0, 14.0), false, 0.10)
					if is_on_wall() or wall_check.is_colliding() or not floor_check.is_colliding():
						_apply_direction(-direction)
				velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
				_hop_timer -= delta
				if _hop_timer <= 0.14:
					sprite.scale = Vector2(BASE_SCALE.x * 1.15, BASE_SCALE.y * 0.85)
				if _hop_timer <= 0.0:
					_hop_timer = 0.35
					_hop_in_air = true
					if wall_check.is_colliding() or not floor_check.is_colliding():
						_apply_direction(-direction)
					velocity = Vector2(direction * 75.0, -210.0)
					sprite.scale = Vector2(BASE_SCALE.x * 0.9, BASE_SCALE.y * 1.12)
			else:
				if is_on_wall():
					_apply_direction(-direction)
			move_and_slide()

		Variant.SKY_DRIFTER:
			_hover_time += delta
			var offset_x := global_position.x - _spawn_pos.x
			if offset_x >= hover_range and direction > 0:
				_apply_direction(-1)
			elif offset_x <= -hover_range and direction < 0:
				_apply_direction(1)
			elif is_on_wall():
				_apply_direction(-direction)

			velocity.x = direction * SPEED * 0.95
			var target_y := _spawn_pos.y + sin(_hover_time * 2.8) * 18.0
			velocity.y = (target_y - global_position.y) * 5.0
			move_and_slide()

			_drift_sparkle_timer -= delta
			if _drift_sparkle_timer <= 0.0:
				_drift_sparkle_timer = 0.32
				_spawn_vfx("broom_sparkles", global_position + Vector2(0, 14.0), false, 0.08)

		Variant.GUARD:
			velocity.x = direction * SPEED * 0.7
			move_and_slide()
			if is_on_floor():
				if is_on_wall() or wall_check.is_colliding() or not floor_check.is_colliding():
					_apply_direction(-direction)
				else:
					_check_lunge_trigger()

		_:
			velocity.x = direction * SPEED
			move_and_slide()
			if is_on_floor():
				if is_on_wall() or wall_check.is_colliding() or not floor_check.is_colliding():
					_apply_direction(-direction)
				else:
					_check_lunge_trigger()


func _check_lunge_trigger() -> void:
	if _lunge_cooldown > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dx := player.global_position.x - global_position.x
	var dy := absf(player.global_position.y - global_position.y)
	if signf(dx) == float(direction) and absf(dx) >= 10.0 and absf(dx) <= LUNGE_RANGE_X and dy <= LUNGE_RANGE_Y:
		_enter_state(State.LUNGE_ATTACK)


func _enter_state(new_state: State) -> void:
	state = new_state
	is_counterable = false
	sprite.scale = BASE_SCALE
	sprite.position.x = 0.0
	sprite.modulate = _base_tint
	dizzy_stars.visible = false

	match new_state:
		State.PATROL:
			_play_anim("walk")
		State.LUNGE_ATTACK:
			_lunge_phase = 0
			_lunge_timer = LUNGE_WINDUP_TIME
			is_counterable = true
			_play_sfx("monster_telegraph", 0.06)
			_play_anim("lunge_windup")
		State.DIZZY:
			_dizzy_time = 0.0
			dizzy_stars.visible = true
			_play_anim("dizzy")
		State.STAGGER:
			_play_anim("hit_stagger")
		State.DEFEAT:
			_play_sfx("monster_poof", 0.06)
			GameState.register_enemy_defeat(global_position, get_parent() if get_parent() else get_tree().current_scene, 1)
			velocity = Vector2.ZERO
			guard_shield.visible = false
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
			_play_anim("defeat_poof")


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.offset.y = ANIM_OFFSETS.get(anim_name, -22.0)


func _apply_direction(new_dir: int) -> void:
	direction = 1 if new_dir >= 0 else -1
	sprite.flip_h = direction < 0
	floor_check.position.x = 10.0 * direction
	wall_check.target_position.x = 12.0 * direction
	floor_check.force_raycast_update()
	wall_check.force_raycast_update()


func take_damage(amount: int = 1) -> void:
	take_hit(amount, global_position.x + float(direction))


func take_hit(amount: int = 1, from_x: float = 0.0) -> void:
	var dir_x := signf(global_position.x - from_x)
	if is_zero_approx(dir_x):
		dir_x = -float(direction)
	take_hit_info({
		"damage": amount,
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
	var breaks_guard: bool = bool(hit_info.get("breaks_guard", false))
	var push_dir := signf(hit_dir.x)
	if is_zero_approx(push_dir):
		push_dir = -float(direction)

	# 1. Sparkle Counter ("Cozy Parry") during lunge wind-up
	if is_counterable:
		is_counterable = false
		hp -= (dmg + 1)
		_play_sfx("sparkle_counter")
		_flash_hit(Color(1.5, 1.4, 0.6, 1.0))
		_shake_camera(3.2 if is_charged else 2.8, 0.14)
		GameState.rumble(0.50, 0.80, 0.18)
		GameState.trigger_hitstop(0.075 if is_charged else 0.065)
		GameState.add_magic(25.0)
		_spawn_vfx("broom_sparkles", global_position + Vector2(0, -6), false, 0.16)
		_spawn_popup("COUNTER!", Color(1.0, 0.9, 0.25, 1.0))
		if hp <= 0:
			_spawn_counter_powerup_drop()
			_enter_state(State.DEFEAT)
			return "counter_kill"
		velocity = Vector2(push_dir * 130.0, -65.0)
		_dizzy_timer = 2.0
		_enter_state(State.DIZZY)
		return "countered"

	# 2. Guard shield check (only from front while guarding & not dizzy)
	if variant == Variant.GUARD and is_guarding and state != State.DIZZY:
		var hitting_front := signf(hit_dir.x) != float(direction)
		if hitting_front:
			if breaks_guard:
				is_guarding = false
				_guard_broken_timer = 3.0
				hp -= dmg
				_play_sfx("guard_break")
				_flash_hit(Color(0.7, 1.4, 1.5, 1.0))
				_shake_camera(2.6, 0.14)
				GameState.rumble(0.50, 0.80, 0.18)
				GameState.trigger_hitstop(0.075 if is_charged else 0.05)
				_spawn_vfx("broom_sparkles", global_position + Vector2(8.0 * direction, -4), false, 0.15)
				_spawn_popup("GUARD BREAK!", Color(0.45, 0.95, 1.0, 1.0))
				if hp <= 0:
					_enter_state(State.DEFEAT)
					return "guard_broken_kill"
				velocity = Vector2(push_dir * 120.0, -55.0)
				_dizzy_timer = 1.5
				_enter_state(State.DIZZY)
				return "guard_broken"
			else:
				_play_sfx("guard_block", 0.05)
				velocity.x = push_dir * 55.0
				guard_shield.modulate = Color(1.8, 1.8, 1.8, 1.0)
				var stw := create_tween()
				stw.tween_property(guard_shield, "modulate", Color.WHITE, 0.12)
				_spawn_vfx("broom_sparkles", global_position + Vector2(10.0 * direction, 0), false, 0.09)
				_spawn_popup("GUARD!", Color.WHITE)
				return "blocked"

	# 3. Standard hit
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

	velocity = Vector2(push_dir * 95.0, 0.0 if variant == Variant.SKY_DRIFTER else -45.0)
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
	velocity = Vector2(push_dir * 165.0, -25.0 if variant == Variant.SKY_DRIFTER else -80.0)
	_dizzy_timer = 0.8
	_enter_state(State.DIZZY)


func _spawn_counter_powerup_drop() -> void:
	if GameState.is_demo_mode or randf() >= 0.25:
		return
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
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
	_flash_tween.tween_property(sprite, "modulate", _base_tint, 0.14)


func _shake_camera(intensity: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("main_camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)


func _spawn_vfx(anim_name: String, world_pos: Vector2, flip_left: bool = false, vfx_scale: float = 0.14) -> void:
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = world_pos
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		vfx.free()
		return
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", anim_name, flip_left, vfx_scale)


func _spawn_popup(text: String, color: Color) -> void:
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0, -22)
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		popup.free()
		return
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)


func _on_animation_finished() -> void:
	match state:
		State.STAGGER:
			_enter_state(State.PATROL)
		State.DEFEAT:
			queue_free()
