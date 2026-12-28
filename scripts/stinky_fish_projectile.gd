extends Area2D

const VFX_SHEET_PATH := "res://art/items/water_twins_vfx.png"
const SLEEP_CLOUD_SCENE := preload("res://scenes/items/stinky_sleep_cloud.tscn")

var velocity: Vector2 = Vector2(130.0, -55.0)
var fall_gravity: float = 240.0

var _life: float = 2.2
var _burst: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2) -> void:
	velocity = vel


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(0, 0, 64, 64))
	sprite.flip_h = velocity.x < 0.0
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _burst:
		return
	_life -= delta
	if _life <= 0.0:
		_trigger_sleep_burst(null)
		return
	velocity.y += fall_gravity * delta
	position += velocity * delta
	sprite.rotation += delta * (9.0 if velocity.x >= 0.0 else -9.0)


func _on_body_entered(body: Node) -> void:
	if _burst or body.is_in_group("enemies"):
		return
	_trigger_sleep_burst(body)


func _trigger_sleep_burst(hit_body: Node) -> void:
	if _burst:
		return
	_burst = true
	set_deferred("monitoring", false)

	if hit_body != null and hit_body.is_in_group("player") and hit_body.has_method("apply_sleepy"):
		hit_body.apply_sleepy(10.0)

	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent != null:
		var cloud := SLEEP_CLOUD_SCENE.instantiate()
		cloud.global_position = global_position
		parent.call_deferred("add_child", cloud)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("stinky_sleep", 0.05, -2.0, 1.0)
	queue_free()
