extends Area2D

const VFX_SHEET_PATH := "res://art/items/christmas_vfx.png"

var velocity: Vector2 = Vector2(140.0, -75.0)
var fall_gravity: float = 290.0
var damage: int = 1

var _life: float = 3.5
var _impacted: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2, dmg: int = 1) -> void:
	velocity = vel
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(0, 0, 64, 64))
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
	sprite.rotation += delta * (8.0 if velocity.x >= 0.0 else -8.0)


func _on_body_entered(body: Node) -> void:
	if _impacted or body.is_in_group("enemies"):
		return
	_impacted = true
	set_deferred("monitoring", false)
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position.x, self)
	_spawn_snow_puff()
	queue_free()


func _spawn_snow_puff() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var puff := Sprite2D.new()
	puff.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(64, 0, 64, 64))
	puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	puff.scale = Vector2(0.24, 0.24)
	puff.global_position = global_position
	puff.z_index = 4
	puff.tree_entered.connect(func() -> void:
		var tw := puff.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "scale", Vector2(0.38, 0.38), 0.24)
		tw.tween_property(puff, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(puff.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", puff)
