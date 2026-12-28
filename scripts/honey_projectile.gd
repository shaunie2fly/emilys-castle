extends Area2D

const VFX_SHEET_PATH := "res://art/items/honey_pollen_vfx.png"
const PUDDLE_SCENE := preload("res://scenes/items/sticky_honey_puddle.tscn")

var velocity: Vector2 = Vector2(135.0, -85.0)
var fall_gravity: float = 320.0
var deals_damage: bool = false

var _life: float = 4.0
var _impacted: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(vel: Vector2, damage_player: bool = false) -> void:
	velocity = vel
	deals_damage = damage_player


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(0, 0, 64, 64))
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

	if body.is_in_group("player"):
		if deals_damage and body.has_method("take_damage"):
			body.take_damage(1, global_position.x, self)
		if body.has_method("apply_sticky_honey"):
			body.apply_sticky_honey(10.0)
		_play_sfx("honey_stick", 0.08, -2.0)
		queue_free()
		return

	# Solid world surface: snap puddle onto floor if hit top surface
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0.0, -8.0),
		global_position + Vector2(0.0, 20.0),
		1
	)
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and Vector2(hit["normal"]).y < -0.5:
		_spawn_or_refresh_puddle(Vector2(hit["position"]))
	_play_sfx("honey_stick", 0.08, -3.0)
	queue_free()


func _spawn_or_refresh_puddle(floor_pos: Vector2) -> void:
	for puddle in get_tree().get_nodes_in_group("honey_puddles"):
		if is_instance_valid(puddle) and puddle is Node2D:
			if (puddle as Node2D).global_position.distance_to(floor_pos) <= 18.0:
				if puddle.has_method("refresh_duration"):
					puddle.refresh_duration(10.0)
				return
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var new_puddle := PUDDLE_SCENE.instantiate()
	new_puddle.global_position = floor_pos
	parent.call_deferred("add_child", new_puddle)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)
