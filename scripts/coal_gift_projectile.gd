extends Area2D

const VFX_SHEET_PATH := "res://art/items/christmas_vfx.png"

var velocity: Vector2 = Vector2(130.0, -110.0)
var fall_gravity: float = 340.0
var damage: int = 1

var _life: float = 2.8
var _bounces_left: int = 1
var _detonated: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2, dmg: int = 1) -> void:
	velocity = vel
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(256, 0, 64, 64))
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _detonated:
		return
	_life -= delta
	if _life <= 0.0:
		_detonate()
		return
	velocity.y += fall_gravity * delta
	position += velocity * delta
	sprite.rotation += delta * (9.0 if velocity.x >= 0.0 else -9.0)


func _on_body_entered(body: Node) -> void:
	if _detonated or body.is_in_group("enemies"):
		return
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position.x, self)
		_detonate()
		return
	if body is TileMapLayer or (body is CollisionObject2D and (body.collision_layer & 1)):
		if _bounces_left > 0 and velocity.y > 0.0:
			_bounces_left -= 1
			velocity.y = -155.0
			velocity.x *= 0.85
			_play_sfx("gift_bounce", 0.06, -3.0, 0.72)
		else:
			_detonate()


func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	set_deferred("monitoring", false)
	_play_sfx("ornament_pop", 0.1, -2.0, 0.82)
	_spawn_blast()
	queue_free()


func _spawn_blast() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var blast := Sprite2D.new()
	blast.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(320, 0, 64, 64))
	blast.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blast.scale = Vector2(0.28, 0.28)
	blast.global_position = global_position
	blast.z_index = 5
	blast.tree_entered.connect(func() -> void:
		var tw := blast.create_tween()
		tw.set_parallel(true)
		tw.tween_property(blast, "scale", Vector2(0.56, 0.56), 0.26).set_ease(Tween.EASE_OUT)
		tw.tween_property(blast, "modulate:a", 0.0, 0.26)
		tw.chain().tween_callback(blast.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", blast)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, pitch_scale)
