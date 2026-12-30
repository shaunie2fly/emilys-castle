extends CharacterBody2D

signal boss_activated()
signal boss_defeated(boss_pos: Vector2)

enum State {
	DORMANT,
	INTRO,
	PROWL,
	TOSS_WINDUP,
	TOSS_FIRE,
	HOP_WINDUP,
	HOP_STOMP,
	CHARGE_WINDUP,
	CHARGE_DASH,
	CHARGE_BONK,
	ROAR_SHAKE,
	STAGGER,
	DIZZY,
	DEFEAT,
}

const SHEET := "res://art/characters/Holiday_Grinch_Normalized.png"
const VFX_SHEET_PATH := "res://art/items/christmas_vfx.png"
const BASE_SCALE := Vector2(0.335, 0.335)
const GRAVITY := 740.0
const INTRO_TIME := 1.15
const TOSS_WINDUP_TIME := 0.50
const HOP_WINDUP_TIME := 0.36
const CHARGE_WINDUP_TIME := 0.52
const CHARGE_BONK_TIME := 0.58
const ROAR_TIME := 0.65
const RECOVER_TIME := 0.28

const COAL_BOMB_SCENE := preload("res://scenes/items/coal_gift_projectile.tscn")
const BOSS_SHOCKWAVE_SCENE := preload("res://scenes/items/boss_shockwave.tscn")
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export var max_hp: int = 18
@export var arena_left_x: float = 2560.0
@export var arena_right_x: float = 3070.0
@export var activation_x: float = 2585.0

var state: State = State.DORMANT
var direction: int = -1
var hp: int = 18
var is_counterable: bool = false

var _phase: int = 1
var _spawn_pos: Vector2 = Vector2.ZERO
var _state_timer: float = 0.0
var _intro_landed: bool = false
var _intro_blip_step: int = 0
var _attack_cd: float = 1.2
var _attack_cycle: int = 0
var _fire_phase: int = 0
var _hop_landed: bool = false
var _charge_dust_timer: float = 0.0
var _bonk_timer: float = 0.0
var _hit_iframe_timer: float = 0.0
var _dizzy_timer: float = 0.0
var _dizzy_time: float = 0.0
var _defeat_burst_idx: int = 0
var _defeat_burst_timer: float = 0.0
var _defeat_finished: bool = false
var _roar_dropped: bool = false
var _phase3_pulse: float = 0.0
var _flash_tween: Tween
var _bar_tween: Tween
var _trail_tween: Tween
var _title_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var throw_tip: Marker2D = $ThrowTip
@onready var dizzy_stars: Node2D = $DizzyStars
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var boss_bar_layer: CanvasLayer = $BossBarLayer
@onready var title_label: Label = $BossBarLayer/BarRoot/TitleLabel
@onready var trail_bar: ProgressBar = $BossBarLayer/BarRoot/TrailBar
@onready var hp_bar: ProgressBar = $BossBarLayer/BarRoot/HPBar


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_spawn_pos = global_position
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{ "name": "idle", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [0, 1, 2, 3], "fps": 6.0, "loop": true },
		{ "name": "walk", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [4, 5, 6, 7], "fps": 9.0, "loop": true },
		{ "name": "attack_windup", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [8], "fps": 8.0, "loop": false },
		{ "name": "attack_fire", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [9, 10], "fps": 12.0, "loop": false },
		{ "name": "hop_stomp", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [11], "fps": 8.0, "loop": false },
		{ "name": "hurt", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [12], "fps": 10.0, "loop": false },
		{ "name": "dizzy", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [13, 14], "fps": 7.0, "loop": true },
		{ "name": "defeat", "texture_path": SHEET, "cols": 4, "rows": 4, "indices": [15], "fps": 8.0, "loop": false },
	])
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	trail_bar.max_value = max_hp
	trail_bar.value = hp
	boss_bar_layer.visible = false
	_apply_direction(-1)
	_enter_state(State.DORMANT)


func reset_to_dormant() -> void:
	if state == State.DEFEAT or state == State.DORMANT:
		return
	global_position = _spawn_pos
	velocity = Vector2.ZERO
	hp = max_hp
	_phase = 1
	_hit_iframe_timer = 0.0
	_attack_cycle = 0
	if _bar_tween and _bar_tween.is_valid():
		_bar_tween.kill()
	if _trail_tween and _trail_tween.is_valid():
		_trail_tween.kill()
	if _title_tween and _title_tween.is_valid():
		_title_tween.kill()
	hp_bar.value = hp
	trail_bar.value = hp
	title_label.text = "★ THE HOLIDAY GRINCH ★"
	title_label.scale = Vector2.ONE
	var sb := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if sb != null:
		sb.bg_color = Color(0.32, 0.82, 0.28, 1.0)
	boss_bar_layer.visible = false
	_apply_direction(-1)
	_enter_state(State.DORMANT)


func _physics_process(delta: float) -> void:
	if state == State.DEFEAT:
		if _defeat_finished:
			return
		_defeat_burst_timer -= delta
		sprite.position.x = sin(_defeat_burst_timer * 60.0) * 2.5
		if _defeat_burst_timer <= 0.0:
			if _defeat_burst_idx < 6:
				_defeat_burst_idx += 1
				_defeat_burst_timer = 0.16
				_spawn_finale_burst(_defeat_burst_idx)
				_play_sfx("ornament_pop", 0.12, -1.0, 0.85 + float(_defeat_burst_idx) * 0.06)
				_shake_camera(3.2, 0.12)
				sprite.modulate = Color(1.6, 1.5, 0.8, 1.0) if (_defeat_burst_idx % 2 == 0) else Color(1.2, 0.65, 0.65, 1.0)
			else:
				_defeat_finished = true
				_finish_defeat_finale()
		return

	if _hit_iframe_timer > 0.0:
		_hit_iframe_timer = maxf(0.0, _hit_iframe_timer - delta)
	if _phase == 3 and state in [State.PROWL, State.CHARGE_DASH, State.HOP_STOMP]:
		_phase3_pulse += delta
		var p := 0.5 + 0.5 * sin(_phase3_pulse * 12.0)
		sprite.modulate = Color(1.0 + 0.18 * p, 1.0 - 0.06 * p, 1.0 - 0.06 * p, 1.0)
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	match state:
		State.DORMANT:
			velocity.x = 0.0
			move_and_slide()
			if not GameState.is_demo_mode:
				var player := get_tree().get_first_node_in_group("player") as Node2D
				if player != null and player.global_position.x >= activation_x and player.global_position.x <= arena_right_x + 24.0:
					_enter_state(State.INTRO)

		State.INTRO:
			_state_timer -= delta
			move_and_slide()
			var elapsed := INTRO_TIME - _state_timer
			var step := int(elapsed / 0.28)
			if step > _intro_blip_step and _intro_blip_step < 3:
				_intro_blip_step = step
				_play_sfx("star_touch", 0.02, -2.0, 0.88 + float(_intro_blip_step) * 0.14)
			if not _intro_landed and is_on_floor():
				_intro_landed = true
				_shake_camera(4.5, 0.22)
				_spawn_vfx("run_dust", global_position + Vector2(-18.0, 26.0), true, 0.22)
				_spawn_vfx("run_dust", global_position + Vector2(18.0, 26.0), false, 0.22)
				_play_sfx("land", 0.04, 1.0)
			if _state_timer <= 0.0:
				hp_bar.value = hp
				trail_bar.value = hp
				_attack_cd = 0.7
				_enter_state(State.PROWL)

		State.PROWL:
			_attack_cd -= delta
			_face_player()
			var prowl_speed := 72.0 if _phase == 3 else (58.0 if _phase == 2 else 46.0)
			velocity.x = direction * prowl_speed
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
			if _attack_cd <= 0.0:
				_choose_next_attack()

		State.TOSS_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			var pulse := 1.0 + 0.30 * (0.5 + 0.5 * sin(_state_timer * 30.0))
			sprite.modulate = Color(pulse * 0.90, pulse * 1.15, pulse * 0.78, 1.0)
			if _state_timer <= 0.0:
				_enter_state(State.TOSS_FIRE)

		State.TOSS_FIRE:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			if _fire_phase == 0 and _state_timer <= 0.0:
				_fire_phase = 1
				_state_timer = RECOVER_TIME
			elif _fire_phase == 1 and _state_timer <= 0.0:
				_attack_cd = _prowl_pause()
				_enter_state(State.PROWL)

		State.HOP_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(State.HOP_STOMP)

		State.HOP_STOMP:
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
			if not _hop_landed and velocity.y > 0.0 and is_on_floor():
				_hop_landed = true
				_state_timer = 0.30
				sprite.scale = Vector2(BASE_SCALE.x * 1.18, BASE_SCALE.y * 0.84)
				_shake_camera(4.5, 0.20)
				_spawn_vfx("run_dust", global_position + Vector2(-18.0, 26.0), true, 0.22)
				_spawn_vfx("run_dust", global_position + Vector2(18.0, 26.0), false, 0.22)
				_play_sfx("land", 0.05, 1.0)
				_spawn_shockwaves()
			elif _hop_landed:
				velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
				sprite.scale = sprite.scale.lerp(BASE_SCALE, minf(1.0, delta * 10.0))
				_state_timer -= delta
				if _state_timer <= 0.0:
					_attack_cd = _prowl_pause()
					_enter_state(State.PROWL)

		State.CHARGE_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			move_and_slide()
			_state_timer -= delta
			_charge_dust_timer -= delta
			if _charge_dust_timer <= 0.0:
				_charge_dust_timer = 0.14
				_spawn_vfx("run_dust", global_position + Vector2(-float(direction) * 14.0, 26.0), direction < 0, 0.14)
			var pulse := 1.0 + 0.30 * (0.5 + 0.5 * sin(_state_timer * 32.0))
			sprite.modulate = Color(pulse * 1.18, pulse * 0.88, pulse * 0.72, 1.0)
			if _state_timer <= 0.0:
				_enter_state(State.CHARGE_DASH)

		State.CHARGE_DASH:
			var dash_spd := 270.0 if _phase == 3 else 230.0
			velocity.x = float(direction) * dash_spd
			_charge_dust_timer -= delta
			move_and_slide()
			if _charge_dust_timer <= 0.0:
				_charge_dust_timer = 0.09
				_spawn_vfx("run_dust", global_position + Vector2(-float(direction) * 16.0, 26.0), direction < 0, 0.16)
			if global_position.x <= arena_left_x + 34.0 or global_position.x >= arena_right_x - 34.0 or is_on_wall():
				global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
				_enter_state(State.CHARGE_BONK)

		State.CHARGE_BONK:
			_bonk_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 240.0 * delta)
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
			sprite.position.x = sin(_bonk_timer * 34.0) * 2.0
			if _bonk_timer <= 0.0:
				sprite.position.x = 0.0
				_attack_cd = _prowl_pause() * 0.8
				_enter_state(State.PROWL)

		State.ROAR_SHAKE:
			velocity.x = 0.0
			move_and_slide()
			_state_timer -= delta
			sprite.position.x = sin(_state_timer * 48.0) * 2.0
			if not _roar_dropped and _state_timer <= ROAR_TIME * 0.65:
				_roar_dropped = true
				_drop_ceiling_bombs()
			if _state_timer <= 0.0:
				sprite.position.x = 0.0
				_attack_cd = _prowl_pause()
				_enter_state(State.PROWL)

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(State.PROWL)

		State.DIZZY:
			_dizzy_timer -= delta
			_dizzy_time += delta
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			move_and_slide()
			global_position.x = clampf(global_position.x, arena_left_x + 34.0, arena_right_x - 34.0)
			sprite.position.x = sin(_dizzy_time * 24.0) * 2.0
			dizzy_stars.visible = true
			dizzy_stars.get_node("StarA").position = Vector2(cos(_dizzy_time * 5.0) * 14.0, sin(_dizzy_time * 5.0) * 4.0)
			dizzy_stars.get_node("StarB").position = Vector2(-cos(_dizzy_time * 5.0) * 14.0, -sin(_dizzy_time * 5.0) * 4.0)
			if _dizzy_timer <= 0.0:
				sprite.position.x = 0.0
				dizzy_stars.visible = false
				_attack_cd = 0.85
				_enter_state(State.PROWL)

	if hurtbox.monitoring and state in [State.PROWL, State.TOSS_WINDUP, State.TOSS_FIRE, State.HOP_WINDUP, State.HOP_STOMP, State.CHARGE_WINDUP, State.CHARGE_DASH]:
		for body in hurtbox.get_overlapping_bodies():
			if body.has_method("take_damage"):
				body.take_damage(1, global_position.x, self)


func _prowl_pause() -> float:
	if _phase == 3:
		return 0.82
	elif _phase == 2:
		return 1.05
	return 1.35


func _choose_next_attack() -> void:
	_face_player()
	_attack_cycle += 1
	if _phase == 1:
		var slot := _attack_cycle % 3
		if slot == 1:
			_enter_state(State.TOSS_WINDUP)
		elif slot == 2:
			_enter_state(State.HOP_WINDUP)
		else:
			_enter_state(State.CHARGE_WINDUP)
	else:
		var slot := _attack_cycle % 4
		if slot == 1:
			_enter_state(State.TOSS_WINDUP)
		elif slot == 2:
			_enter_state(State.HOP_WINDUP)
		elif slot == 3:
			_enter_state(State.CHARGE_WINDUP)
		else:
			_enter_state(State.ROAR_SHAKE)


func _enter_state(new_state: State) -> void:
	state = new_state
	is_counterable = false
	sprite.scale = BASE_SCALE
	sprite.position = Vector2.ZERO
	sprite.modulate = Color.WHITE
	dizzy_stars.visible = false

	match new_state:
		State.DORMANT:
			_play_anim("idle")
		State.INTRO:
			_state_timer = INTRO_TIME
			_intro_landed = false
			_intro_blip_step = 0
			global_position.y = 70.0
			velocity = Vector2(0.0, 60.0)
			_face_player()
			boss_bar_layer.visible = true
			hp_bar.value = 0.0
			trail_bar.value = 0.0
			if _bar_tween and _bar_tween.is_valid():
				_bar_tween.kill()
			_bar_tween = create_tween()
			_bar_tween.set_parallel(true)
			_bar_tween.tween_property(hp_bar, "value", float(hp), 0.85).set_ease(Tween.EASE_OUT)
			_bar_tween.tween_property(trail_bar, "value", float(hp), 0.85).set_ease(Tween.EASE_OUT)
			_play_anim("hop_stomp")
			_play_sfx("grinch_laugh", 0.02, 0.5)
			_spawn_popup("MY PRESENTS!", Color(0.56, 1.0, 0.42, 1.0))
			boss_activated.emit()
		State.PROWL:
			_play_anim("walk")
		State.TOSS_WINDUP:
			_state_timer = TOSS_WINDUP_TIME
			is_counterable = true
			sprite.scale = Vector2(BASE_SCALE.x * 1.12, BASE_SCALE.y * 0.90)
			_play_sfx("monster_telegraph", 0.04)
			_play_anim("attack_windup")
		State.TOSS_FIRE:
			_fire_phase = 0
			_state_timer = 0.22
			sprite.scale = Vector2(BASE_SCALE.x * 0.92, BASE_SCALE.y * 1.10)
			_play_anim("attack_fire")
			_fire_coal_bombs()
		State.HOP_WINDUP:
			_state_timer = HOP_WINDUP_TIME
			sprite.scale = Vector2(BASE_SCALE.x * 1.22, BASE_SCALE.y * 0.78)
			_play_sfx("monster_telegraph", 0.08)
			_play_anim("attack_windup")
		State.HOP_STOMP:
			_hop_landed = false
			_face_player()
			velocity = Vector2(float(direction) * (170.0 if _phase == 3 else 142.0), -345.0)
			sprite.scale = Vector2(BASE_SCALE.x * 0.88, BASE_SCALE.y * 1.14)
			_play_sfx("grinch_laugh", 0.06, -0.5)
			_play_anim("hop_stomp")
		State.CHARGE_WINDUP:
			_state_timer = CHARGE_WINDUP_TIME
			_charge_dust_timer = 0.0
			is_counterable = true
			_face_player()
			sprite.scale = Vector2(BASE_SCALE.x * 1.18, BASE_SCALE.y * 0.84)
			_play_sfx("monster_telegraph", 0.02)
			_play_anim("attack_windup")
		State.CHARGE_DASH:
			_charge_dust_timer = 0.0
			sprite.scale = Vector2(BASE_SCALE.x * 1.16, BASE_SCALE.y * 0.88)
			_play_sfx("penguin_slide", 0.04, 0.5, 0.78)
			_play_anim("attack_fire")
		State.CHARGE_BONK:
			_bonk_timer = CHARGE_BONK_TIME
			velocity = Vector2(-float(direction) * 95.0, -90.0)
			_shake_camera(3.5, 0.16)
			_play_sfx("guard_block", 0.05, 0.0, 0.75)
			_spawn_popup("BONK!", Color(1.0, 0.86, 0.36, 1.0))
			_play_anim("dizzy")
		State.ROAR_SHAKE:
			_state_timer = ROAR_TIME
			_roar_dropped = false
			_shake_camera(3.8, 0.35)
			_play_sfx("grinch_laugh", 0.0, 0.5)
			_spawn_popup("TAKE THAT!", Color(1.0, 0.52, 0.42, 1.0))
			_play_anim("hop_stomp")
		State.STAGGER:
			_state_timer = 0.22
			_play_anim("hurt")
		State.DIZZY:
			_dizzy_time = 0.0
			dizzy_stars.visible = true
			_play_anim("dizzy")
		State.DEFEAT:
			remove_from_group("enemies")
			boss_bar_layer.visible = false
			velocity = Vector2.ZERO
			collision_shape.set_deferred("disabled", true)
			hurtbox.set_deferred("monitoring", false)
			_defeat_burst_idx = 0
			_defeat_burst_timer = 0.08
			_defeat_finished = false
			_play_anim("hurt")


func _finish_defeat_finale() -> void:
	sprite.position = Vector2.ZERO
	_play_sfx("grinch_defeat", 0.0, 0.0)
	_spawn_popup("HOLIDAY SAVED!", Color(1.0, 0.92, 0.3, 1.0))
	_spawn_victory_stars()
	if not GameState.has_golden_heart:
		GameState.has_golden_heart = true
		GameState.health_changed.emit(GameState.health, GameState.max_health, GameState.has_golden_heart)
	boss_defeated.emit(global_position)
	_play_anim("defeat")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", BASE_SCALE * 1.65, 0.60)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.60)
	tw.chain().tween_callback(queue_free)


func _spawn_finale_burst(idx: int) -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var rect := Rect2(320, 0, 64, 64) if (idx % 2 == 0) else Rect2(192, 0, 64, 64)
	var burst := Sprite2D.new()
	burst.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, rect)
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.scale = Vector2(0.32, 0.32)
	burst.global_position = global_position + Vector2(randf_range(-24.0, 24.0), randf_range(-34.0, 14.0))
	burst.z_index = 6
	burst.tree_entered.connect(func() -> void:
		var tw := burst.create_tween()
		tw.set_parallel(true)
		tw.tween_property(burst, "scale", Vector2(0.72, 0.72), 0.28).set_ease(Tween.EASE_OUT)
		tw.tween_property(burst, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(burst.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", burst)


func _fire_coal_bombs() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var velocities: Array[Vector2] = []
	if _phase == 1:
		velocities.append(Vector2(float(direction) * 116.0, -148.0))
		velocities.append(Vector2(float(direction) * 172.0, -112.0))
	elif _phase == 2:
		velocities.append(Vector2(float(direction) * 96.0, -165.0))
		velocities.append(Vector2(float(direction) * 145.0, -135.0))
		velocities.append(Vector2(float(direction) * 192.0, -104.0))
	else:
		velocities.append(Vector2(float(direction) * 84.0, -172.0))
		velocities.append(Vector2(float(direction) * 128.0, -148.0))
		velocities.append(Vector2(float(direction) * 168.0, -124.0))
		velocities.append(Vector2(float(direction) * 208.0, -98.0))
	for vel in velocities:
		var bomb := COAL_BOMB_SCENE.instantiate()
		bomb.global_position = throw_tip.global_position
		bomb.configure(vel, 1)
		parent.call_deferred("add_child", bomb)
	_play_sfx("snowball_throw", 0.06, 0.0)


func _spawn_shockwaves() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var spd := 205.0 if _phase == 3 else 170.0
	for dir_x in [-1, 1]:
		var wave := BOSS_SHOCKWAVE_SCENE.instantiate()
		wave.global_position = Vector2(global_position.x + float(dir_x) * 18.0, 208.0)
		wave.configure(dir_x, spd, 1, arena_left_x + 12.0, arena_right_x - 12.0)
		parent.call_deferred("add_child", wave)


func _drop_ceiling_bombs() -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var count := 4 if _phase == 3 else 3
	var left_pad := arena_left_x + 56.0
	var right_pad := arena_right_x - 56.0
	_play_sfx("icicle_crack", 0.06, -1.0)
	for i in count:
		var t := float(i) / float(maxi(1, count - 1))
		var drop_x := lerpf(left_pad, right_pad, t)
		var warn := Label.new()
		warn.text = "!"
		warn.z_index = 6
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		warn.position = Vector2(drop_x - 8.0, 12.0)
		warn.custom_minimum_size = Vector2(16.0, 18.0)
		warn.add_theme_color_override("font_color", Color(1.0, 0.28, 0.36, 1.0))
		warn.add_theme_color_override("font_outline_color", Color(1.0, 0.94, 0.42, 1.0))
		warn.add_theme_constant_override("outline_size", 2)
		warn.add_theme_font_size_override("font_size", 14)
		warn.tree_entered.connect(func() -> void:
			var tw := warn.create_tween()
			for _b in 3:
				tw.tween_property(warn, "modulate:a", 0.2, 0.075)
				tw.tween_property(warn, "modulate:a", 1.0, 0.075)
			tw.tween_callback(func() -> void:
				warn.queue_free()
				if not is_instance_valid(parent) or not is_instance_valid(self) or state == State.DEFEAT:
					return
				var bomb := COAL_BOMB_SCENE.instantiate()
				bomb.global_position = Vector2(drop_x, 30.0)
				bomb.configure(Vector2(0.0, 24.0), 1)
				parent.call_deferred("add_child", bomb)
			)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", warn)


func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dx := player.global_position.x - global_position.x
	if absf(dx) > 6.0:
		_apply_direction(1 if dx >= 0.0 else -1)


func _apply_direction(new_dir: int) -> void:
	direction = 1 if new_dir >= 0 else -1
	sprite.flip_h = direction < 0
	throw_tip.position.x = absf(throw_tip.position.x) * direction


func _play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.offset.y = 0.0 if anim_name == "defeat" else -21.0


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
	if state in [State.DEFEAT, State.DORMANT, State.INTRO] or _hit_iframe_timer > 0.0:
		return "ignored"
	_hit_iframe_timer = 0.22
	var dmg: int = int(hit_info.get("damage", 1))
	var hit_dir: Vector2 = hit_info.get("direction", Vector2(-direction, 0.0))
	var is_charged: bool = bool(hit_info.get("is_charged", false))
	var push_dir := signf(hit_dir.x)
	if is_zero_approx(push_dir):
		push_dir = -float(direction)

	if is_counterable:
		is_counterable = false
		hp = maxi(0, hp - (dmg + 1))
		_update_hp_bar()
		_play_sfx("sparkle_counter")
		_flash_hit(Color(1.5, 1.4, 0.6, 1.0))
		_shake_camera(3.8, 0.16)
		GameState.rumble(0.55, 0.85, 0.20)
		GameState.trigger_hitstop(0.07)
		GameState.add_magic(25.0)
		_spawn_vfx("broom_sparkles", global_position + Vector2(0.0, -12.0), false, 0.22)
		_spawn_popup("COUNTER!", Color(1.0, 0.9, 0.25, 1.0))
		if hp <= 0:
			_enter_state(State.DEFEAT)
			return "counter_kill"
		_check_phase_transition()
		velocity = Vector2(push_dir * 120.0, -60.0)
		_dizzy_timer = 2.0
		_enter_state(State.DIZZY)
		return "countered"

	hp = maxi(0, hp - dmg)
	_update_hp_bar()
	if hp > 0:
		_play_sfx("monster_hit", 0.06)
	_flash_hit(Color(1.0, 0.25, 0.25, 1.0))
	_shake_camera(2.8 if is_charged else 1.6, 0.12 if is_charged else 0.08)
	GameState.trigger_hitstop(0.07 if is_charged else 0.035)
	_spawn_popup("%d!" % dmg, Color(1.0, 0.85, 0.25, 1.0) if is_charged else Color(1.0, 0.95, 0.75, 1.0))
	if hp <= 0:
		_enter_state(State.DEFEAT)
		return "defeated"
	_check_phase_transition()
	if state not in [State.DIZZY, State.CHARGE_BONK]:
		velocity = Vector2(push_dir * 70.0, -30.0)
		_enter_state(State.STAGGER)
	return "hit"


func _check_phase_transition() -> void:
	var sb := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if _phase < 2 and hp <= 12:
		_phase = 2
		_flash_hit(Color(1.2, 1.35, 0.65, 1.0))
		_shake_camera(3.0, 0.20)
		GameState.trigger_hitstop(0.055)
		_play_sfx("grinch_laugh", 0.0, 0.0)
		_spawn_popup("NAUGHTY MODE!", Color(1.0, 0.82, 0.28, 1.0))
		_punch_title_label("★ THE HOLIDAY GRINCH · PHASE 2 ★")
		if sb != null:
			sb.bg_color = Color(0.95, 0.62, 0.18, 1.0)
	if _phase < 3 and hp <= 6:
		_phase = 3
		_flash_hit(Color(1.45, 0.62, 0.62, 1.0))
		_shake_camera(3.0, 0.20)
		GameState.trigger_hitstop(0.055)
		_play_sfx("grinch_laugh", -0.05, 0.5)
		_spawn_popup("MAXIMUM GRINCH!", Color(1.0, 0.34, 0.42, 1.0))
		_punch_title_label("★ THE HOLIDAY GRINCH · FINAL PHASE ★")
		if sb != null:
			sb.bg_color = Color(0.94, 0.20, 0.30, 1.0)


func _punch_title_label(new_text: String) -> void:
	title_label.text = new_text
	title_label.pivot_offset = title_label.size * 0.5 if title_label.size != Vector2.ZERO else Vector2(105.0, 6.0)
	title_label.scale = Vector2(1.24, 1.24)
	if _title_tween and _title_tween.is_valid():
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.tween_property(title_label, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_hp_bar() -> void:
	hp_bar.value = hp
	if _trail_tween and _trail_tween.is_valid():
		_trail_tween.kill()
	if trail_bar.value > float(hp):
		_trail_tween = create_tween()
		_trail_tween.tween_interval(0.14)
		_trail_tween.tween_property(trail_bar, "value", float(hp), 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		trail_bar.value = hp


func apply_bubble_bounce(from_x: float) -> void:
	if state in [State.DEFEAT, State.DORMANT, State.INTRO] or _hit_iframe_timer > 0.0:
		return
	_hit_iframe_timer = 0.22
	var push_dir := signf(global_position.x - from_x)
	if is_zero_approx(push_dir):
		push_dir = -float(direction)
	hp = maxi(0, hp - 1)
	_update_hp_bar()
	_flash_hit(Color(0.75, 1.35, 1.5, 1.0))
	_spawn_vfx("broom_sparkles", global_position, false, 0.18)
	_spawn_popup("BOUNCE!", Color(0.65, 0.95, 1.0, 1.0))
	if hp <= 0:
		_enter_state(State.DEFEAT)
		return
	_check_phase_transition()
	velocity = Vector2(push_dir * 140.0, -65.0)
	_dizzy_timer = 0.8
	_enter_state(State.DIZZY)


func _spawn_victory_stars() -> void:
	if GameState.is_demo_mode:
		return
	var parent := _spawn_parent()
	if parent == null:
		return
	for i in 12:
		var star := GOLDEN_STAR_SCENE.instantiate()
		star.global_position = global_position + Vector2(0.0, -14.0)
		parent.call_deferred("add_child", star)
		var ang := lerpf(-2.6, -0.54, float(i) / 11.0)
		star.call_deferred("launch", Vector2(cos(ang) * randf_range(120.0, 185.0), sin(ang) * randf_range(160.0, 225.0)))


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


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, pitch_scale)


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
	popup.global_position = global_position + Vector2(0.0, -44.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
