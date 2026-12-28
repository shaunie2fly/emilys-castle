extends Area2D

const VFX_SHEET_PATH := "res://art/items/christmas_vfx.png"

var velocity: Vector2 = Vector2(-60.0, 40.0)
var fall_gravity: float = 160.0
var damage: int = 1

var _life: float = 4.2
var _impacted: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2, dmg: int = 1) -> void:
	velocity = vel
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(128, 0, 64, 64))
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
	sprite.rotation = sin(_life * 10.0) * 0.28


func _on_body_entered(body: Node) -> void:
	if _impacted or body.is_in_group("enemies"):
		return
	_impacted = true
	set_deferred("monitoring", false)
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, global_position.x, self)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("ornament_pop", 0.06, -3.0, 1.0)
	_spawn_burst()
	queue_free()


func _spawn_burst() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var burst := Sprite2D.new()
	burst.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(192, 0, 64, 64))
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.scale = Vector2(0.24, 0.24)
	burst.global_position = global_position
	burst.z_index = 4
	burst.tree_entered.connect(func() -> void:
		var tw := burst.create_tween()
		tw.set_parallel(true)
		tw.tween_property(burst, "scale", Vector2(0.40, 0.40), 0.26)
		tw.tween_property(burst, "modulate:a", 0.0, 0.26)
		tw.chain().tween_callback(burst.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", burst)
