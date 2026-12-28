extends Area2D

const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const VFX_SHEET := "res://art/items/Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png"
const BASE_SCALE := Vector2(0.11, 0.11)

@export var speed: float = 300.0
@export var lifetime: float = 1.2
@export var damage: int = 1

var direction: Vector2 = Vector2.RIGHT
var is_charged: bool = false
var is_rainbow_comet: bool = false
var pierce_remaining: int = 0
var breaks_guard: bool = false
var hit_targets: Array[int] = []

var _hit: bool = false
var _deflected: bool = false
var _deflect_vel: Vector2 = Vector2.ZERO
var _life_timer: float = 0.0
var _trail_spark_timer: float = 0.0
var _wobble_timer: float = 0.0
var _rainbow_time: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var comet_trail: Line2D = $CometTrail


func configure(dir: Vector2, charged: bool = false, rainbow_comet: bool = false) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.0 else Vector2.RIGHT
	is_charged = charged
	is_rainbow_comet = is_charged and rainbow_comet
	if is_charged:
		damage = 3
		speed = 360.0
		lifetime = 1.8
		pierce_remaining = 5 if is_rainbow_comet else 3
		breaks_guard = true
	else:
		damage = 2 if GameState.has_comet_wand else 1
		speed = 300.0
		lifetime = 1.2
		pierce_remaining = 0
		breaks_guard = false


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "charged_comet_fly",
			"texture_path": VFX_SHEET,
			"cols": 4,
			"rows": 4,
			"row": 1,
			"fps": 13.0,
			"loop": true,
		},
		{
			"name": "star_bolt_fly",
			"texture_path": VFX_SHEET,
			"cols": 4,
			"rows": 4,
			"row": 2,
			"fps": 14.0,
			"loop": true,
		},
		{
			"name": "comet_impact",
			"texture_path": VFX_SHEET,
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 14.0,
			"loop": false,
		},
	])
	sprite.flip_h = direction.x < 0.0
	var local_pitch := Vector2(absf(direction.x), direction.y).angle()
	sprite.rotation = -local_pitch if sprite.flip_h else local_pitch
	if is_charged:
		sprite.scale = BASE_SCALE * (1.55 if is_rainbow_comet else 1.3)
		if is_rainbow_comet and has_node("CollisionShape2D"):
			$CollisionShape2D.scale = Vector2(1.35, 1.35)
		sprite.modulate = Color(1.15, 1.08, 0.92, 1.0)
		sprite.play("charged_comet_fly")
		_setup_comet_trail()
	else:
		sprite.scale = BASE_SCALE
		sprite.modulate = Color(1.1, 1.05, 0.95, 1.0) if GameState.has_comet_wand else Color.WHITE
		sprite.play("star_bolt_fly")
		comet_trail.visible = false

	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	sprite.animation_finished.connect(_on_animation_finished)


func _setup_comet_trail() -> void:
	var grad := Gradient.new()
	if is_rainbow_comet:
		grad.colors = PackedColorArray([
			Color(0.35, 0.92, 1.0, 0.0),
			Color(1.0, 0.45, 0.85, 0.7),
			Color(1.0, 0.95, 0.45, 0.95),
		])
	else:
		grad.colors = PackedColorArray([
			Color(1.0, 0.45, 0.1, 0.0),
			Color(1.0, 0.72, 0.18, 0.55),
			Color(1.0, 0.95, 0.55, 0.85),
		])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	comet_trail.gradient = grad
	comet_trail.clear_points()
	comet_trail.add_point(global_position)
	comet_trail.visible = true


func _physics_process(delta: float) -> void:
	if _deflected:
		position += _deflect_vel * delta
		_deflect_vel.y += 450.0 * delta
		return
	if _hit:
		return

	position += direction * speed * delta
	_life_timer += delta

	if is_charged:
		if is_rainbow_comet:
			_rainbow_time += delta * 2.2
			sprite.modulate = Color.from_hsv(fmod(_rainbow_time, 1.0), 0.45, 1.25, 1.0)
		comet_trail.add_point(global_position)
		if comet_trail.get_point_count() > 10:
			comet_trail.remove_point(0)
		_trail_spark_timer -= delta
		if _trail_spark_timer <= 0.0:
			_trail_spark_timer = 0.06
			_spawn_dust_spark("broom_sparkles", global_position, 0.08, Color(1.0, 0.85, 0.4, 0.55))
		_wobble_timer -= delta
		if _wobble_timer <= 0.0:
			_wobble_timer = 0.10
			_shake_camera(0.6, 0.08)
	else:
		sprite.position.y = sin(_life_timer * 24.0) * 2.0

	if _life_timer >= lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _hit or _deflected:
		return
	var id := body.get_instance_id()
	if id in hit_targets:
		return
	hit_targets.append(id)

	var hit_enemy := body.is_in_group("enemies")
	var hit_breakable := body.is_in_group("breakable")
	if hit_enemy or hit_breakable:
		var outcome := ""
		var hit_info := {
			"damage": damage,
			"direction": direction,
			"is_charged": is_charged,
			"breaks_guard": breaks_guard,
			"source_pos": global_position,
		}
		if body.has_method("take_hit_info"):
			outcome = body.take_hit_info(hit_info)
		elif body.has_method("take_hit"):
			body.take_hit(damage, global_position.x)
		elif body.has_method("take_damage"):
			body.take_damage(damage)

		if outcome == "blocked":
			_deflected = true
			set_deferred("monitoring", false)
			comet_trail.visible = false
			_deflect_vel = Vector2(-direction.x * 110.0, -140.0)
			_spawn_dust_spark("comet_impact", global_position, 0.08, Color.WHITE)
			get_tree().create_timer(0.18).timeout.connect(queue_free)
			return

		if hit_breakable:
			GameState.trigger_hitstop(0.075 if is_charged else 0.04)

		if hit_enemy and pierce_remaining > 0:
			pierce_remaining -= 1
			_play_sfx("bolt_impact", 0.06, -2.0)
			_spawn_dust_spark("comet_impact", global_position, 0.14, Color.WHITE)
			return
	else:
		# Solid wall / tile / platform obstruction impact
		if body.has_method("activate_by_wand"):
			body.activate_by_wand()
		_shake_camera(1.6 if is_charged else 0.85, 0.09)
		_play_sfx("bolt_impact", 0.06, 0.0 if is_charged else -3.0)

	if hit_breakable:
		_play_sfx("bolt_impact", 0.06, -2.0)

	_trigger_terminal_impact()


func _on_area_entered(area: Area2D) -> void:
	if _hit or _deflected:
		return
	if is_charged and area.is_in_group("enemy_projectiles"):
		_spawn_dust_spark("comet_impact", area.global_position, 0.14, Color(1.0, 0.95, 0.55, 1.0))
		_play_sfx("bolt_impact", 0.12, -2.0)
		area.queue_free()
		return
	if area.has_method("on_wand_hit"):
		area.on_wand_hit()
		_play_sfx("bolt_impact", 0.06, -2.0)
		_shake_camera(1.2 if is_charged else 0.7, 0.07)
		_trigger_terminal_impact()
	elif area.get_parent() != null and area.get_parent().has_method("activate_by_wand"):
		if area.get_parent().activate_by_wand():
			_play_sfx("bolt_impact", 0.06, -2.0)
			_shake_camera(1.2 if is_charged else 0.7, 0.07)
			_trigger_terminal_impact()


func _trigger_terminal_impact() -> void:
	_hit = true
	set_deferred("monitoring", false)
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.flip_h = false
	sprite.scale = BASE_SCALE * (1.55 if is_rainbow_comet else (1.35 if is_charged else 1.0))
	comet_trail.visible = false
	comet_trail.clear_points()
	sprite.play("comet_impact")


func _spawn_dust_spark(anim_name: String, pos: Vector2, vfx_scale: float, tint: Color) -> void:
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = pos
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		vfx.free()
		return
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", anim_name, false, vfx_scale, tint)


func _shake_camera(intensity: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("main_camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)


func _on_animation_finished() -> void:
	if _hit and sprite.animation == "comet_impact":
		queue_free()
