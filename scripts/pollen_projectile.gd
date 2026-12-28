extends Area2D

const VFX_SHEET_PATH := "res://art/items/honey_pollen_vfx.png"

var velocity: Vector2 = Vector2(-120.0, 25.0)
var fall_gravity: float = 110.0
var damage: int = 1

var _life: float = 4.5
var _impacted: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2, dmg: int = 1) -> void:
	velocity = vel
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(128, 0, 64, 64))
	sprite.flip_h = velocity.x < 0.0
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	velocity.y += fall_gravity * delta
	position += velocity * delta
	sprite.flip_h = velocity.x < 0.0
	var local_pitch := Vector2(absf(velocity.x), velocity.y).angle()
	sprite.rotation = -local_pitch if sprite.flip_h else local_pitch


func _on_body_entered(body: Node) -> void:
	if _impacted:
		return
	if body.is_in_group("enemies"):
		return
	_impacted = true
	set_deferred("monitoring", false)

	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position.x, self)

	_spawn_pollen_splash()
	queue_free()


func _spawn_pollen_splash() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var splash := Sprite2D.new()
	splash.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(192, 0, 64, 64))
	splash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	splash.scale = Vector2(0.18, 0.18)
	splash.flip_h = velocity.x < 0.0
	splash.global_position = global_position
	splash.z_index = 4
	splash.tree_entered.connect(func() -> void:
		var tw := splash.create_tween()
		tw.set_parallel(true)
		tw.tween_property(splash, "scale", Vector2(0.30, 0.30), 0.24)
		tw.tween_property(splash, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(splash.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", splash)
