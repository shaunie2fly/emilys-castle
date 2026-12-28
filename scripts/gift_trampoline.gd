extends Area2D

const PROPS_TEX := "res://art/world/winter_props.png"
const RECT_IDLE := Rect2(128, 0, 48, 48)
const RECT_SQUASH := Rect2(176, 0, 48, 48)

@export var bounce_velocity: float = -490.0
@export var held_jump_bonus: float = -55.0

var _tex_idle: AtlasTexture
var _tex_squash: AtlasTexture
var _cooldown: float = 0.0
var _bounce_tween: Tween

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_tex_idle = SpriteHelper.make_atlas(PROPS_TEX, RECT_IDLE)
	_tex_squash = SpriteHelper.make_atlas(PROPS_TEX, RECT_SQUASH)
	sprite.texture = _tex_idle
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		return
	for body in get_overlapping_bodies():
		_try_bounce(body)


func _on_body_entered(body: Node) -> void:
	_try_bounce(body)


func _try_bounce(body: Node) -> void:
	if _cooldown > 0.0 or not body.is_in_group("player"):
		return
	if not body.has_method("launch_trampoline"):
		return
	var vel_y := 0.0
	if "velocity" in body:
		vel_y = float(body.velocity.y)
	if vel_y < -25.0:
		return
	_cooldown = 0.18
	var boost := held_jump_bonus if Input.is_action_pressed("jump") else 0.0
	body.launch_trampoline(bounce_velocity + boost)
	_play_bounce_visual()
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("gift_bounce", 0.06, -1.0, 1.0)


func _play_bounce_visual() -> void:
	sprite.texture = _tex_squash
	sprite.scale = Vector2(0.88, 0.62)
	if _bounce_tween and _bounce_tween.is_valid():
		_bounce_tween.kill()
	_bounce_tween = create_tween()
	_bounce_tween.tween_property(sprite, "scale", Vector2(0.68, 0.90), 0.10).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_callback(func() -> void: sprite.texture = _tex_idle)
	_bounce_tween.tween_property(sprite, "scale", Vector2(0.75, 0.75), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var colors := [Color(1.0, 0.9, 0.35, 1.0), Color(1.0, 0.42, 0.56, 1.0), Color(0.62, 0.96, 1.0, 1.0)]
	for i in 6:
		var spark := Polygon2D.new()
		spark.z_index = 5
		spark.color = colors[i % colors.size()]
		spark.polygon = PackedVector2Array([-2, 0, 0, -2, 2, 0, 0, 2])
		spark.global_position = global_position + Vector2(randf_range(-10.0, 10.0), -10.0)
		var target := spark.global_position + Vector2(randf_range(-20.0, 20.0), randf_range(-26.0, -8.0))
		spark.tree_entered.connect(func() -> void:
			var tw := spark.create_tween()
			tw.set_parallel(true)
			tw.tween_property(spark, "global_position", target, 0.34).set_ease(Tween.EASE_OUT)
			tw.tween_property(spark, "modulate:a", 0.0, 0.34)
			tw.chain().tween_callback(spark.queue_free)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", spark)
