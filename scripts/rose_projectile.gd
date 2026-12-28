extends Area2D

const VFX_SHEET_PATH := "res://art/items/water_twins_vfx.png"
const SPEED := 155.0
const WAVE_AMPLITUDE := 6.0
const WAVE_FREQUENCY := 9.0

var direction: Vector2 = Vector2.RIGHT
var damage: int = 1
var fall_gravity: float = 0.0

var _elapsed: float = 0.0
var _life: float = 3.5
var _impacted: bool = false
var _last_wave: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func configure(dir: Vector2, dmg: int = 1) -> void:
	direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "spin",
			"texture_path": VFX_SHEET_PATH,
			"cols": 5, "rows": 1, "indices": [2], "fps": 10.0, "loop": true,
		},
		{
			"name": "bloom",
			"texture_path": VFX_SHEET_PATH,
			"cols": 5, "rows": 1, "indices": [3], "fps": 10.0, "loop": true,
		},
	])
	sprite.play("spin")
	sprite.flip_h = direction.x < 0.0
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_elapsed += delta
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	if _elapsed >= 0.14 and sprite.animation != "bloom":
		sprite.play("bloom")

	var perp := Vector2(-direction.y, direction.x)
	var wave := sin(_elapsed * WAVE_FREQUENCY) * WAVE_AMPLITUDE
	var wave_delta := wave - _last_wave
	_last_wave = wave

	position += direction * SPEED * delta + perp * wave_delta
	var local_pitch := Vector2(absf(direction.x), direction.y).angle()
	sprite.flip_h = direction.x < 0.0
	sprite.rotation = -local_pitch if sprite.flip_h else local_pitch


func _on_body_entered(body: Node) -> void:
	if _impacted or body.is_in_group("enemies"):
		return
	_impacted = true
	set_deferred("monitoring", false)

	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position.x, self)

	_spawn_rose_splash()
	queue_free()


func _spawn_rose_splash() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var splash := Sprite2D.new()
	splash.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(256, 0, 64, 64))
	splash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	splash.scale = Vector2(0.22, 0.22)
	splash.flip_h = direction.x < 0.0
	splash.global_position = global_position
	splash.z_index = 4
	splash.tree_entered.connect(func() -> void:
		var tw := splash.create_tween()
		tw.set_parallel(true)
		tw.tween_property(splash, "scale", Vector2(0.34, 0.34), 0.26)
		tw.tween_property(splash, "modulate:a", 0.0, 0.26)
		tw.chain().tween_callback(splash.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", splash)
