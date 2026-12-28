extends Area2D

enum State { HANGING, SHAKING, FALLING, RESPAWNING }

const PROPS_TEX := "res://art/world/winter_props.png"
const RECT_ICICLE := Rect2(288, 128, 24, 40)
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")

@export var trigger_x_range: float = 42.0
@export var trigger_max_drop: float = 175.0
@export var shake_duration: float = 0.42
@export var fall_gravity: float = 680.0
@export var respawn_time: float = 4.5

var state: State = State.HANGING
var _spawn_pos: Vector2 = Vector2.ZERO
var _state_timer: float = 0.0
var _vel_y: float = 0.0
var _fade_tween: Tween

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_spawn_pos = global_position
	sprite.texture = SpriteHelper.make_atlas(PROPS_TEX, RECT_ICICLE)
	body_entered.connect(_on_body_entered)
	_enter_state(State.HANGING)


func _physics_process(delta: float) -> void:
	match state:
		State.HANGING:
			if GameState.is_demo_mode:
				return
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player == null:
				return
			var dx := absf(player.global_position.x - _spawn_pos.x)
			var dy := player.global_position.y - _spawn_pos.y
			if dx <= trigger_x_range and dy > 4.0 and dy <= trigger_max_drop:
				_enter_state(State.SHAKING)

		State.SHAKING:
			_state_timer -= delta
			global_position.x = _spawn_pos.x + sin(_state_timer * 65.0) * 1.5
			if _state_timer <= 0.0:
				global_position.x = _spawn_pos.x
				_enter_state(State.FALLING)

		State.FALLING:
			_vel_y += fall_gravity * delta
			global_position.y += _vel_y * delta
			if global_position.y - _spawn_pos.y > trigger_max_drop + 80.0:
				_shatter()

		State.RESPAWNING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(State.HANGING)
				sprite.modulate.a = 0.0
				if _fade_tween and _fade_tween.is_valid():
					_fade_tween.kill()
				_fade_tween = create_tween()
				_fade_tween.tween_property(sprite, "modulate:a", 1.0, 0.35)


func _on_body_entered(body: Node) -> void:
	if state != State.FALLING:
		return
	if body.is_in_group("enemies"):
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(1, global_position.x, self)
		_shatter()
	elif body is TileMapLayer or (body is CollisionObject2D and (body.collision_layer & 1)):
		_shatter()


func _shatter() -> void:
	if state == State.RESPAWNING:
		return
	_play_sfx("ice_skid", 0.14, -4.0)
	_spawn_shards()
	_enter_state(State.RESPAWNING)


func _enter_state(new_state: State) -> void:
	state = new_state
	match new_state:
		State.HANGING:
			global_position = _spawn_pos
			_vel_y = 0.0
			visible = true
			sprite.modulate = Color.WHITE
			set_deferred("monitoring", false)
			collision_shape.set_deferred("disabled", true)
		State.SHAKING:
			_state_timer = shake_duration
			_play_sfx("icicle_crack", 0.08, -2.0)
			_spawn_frost_spark()
		State.FALLING:
			_vel_y = 20.0
			set_deferred("monitoring", true)
			collision_shape.set_deferred("disabled", false)
		State.RESPAWNING:
			_state_timer = respawn_time
			visible = false
			set_deferred("monitoring", false)
			collision_shape.set_deferred("disabled", true)


func _spawn_frost_spark() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = _spawn_pos + Vector2(0.0, 4.0)
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", "broom_sparkles", false, 0.09)


func _spawn_shards() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	for i in 5:
		var shard := Polygon2D.new()
		shard.z_index = 4
		shard.color = Color(0.84, 0.96, 1.0, 0.95) if (i % 2 == 0) else Color(0.46, 0.82, 0.98, 0.95)
		shard.polygon = PackedVector2Array([-2, -1, 2, -1, 0, 3])
		shard.global_position = global_position + Vector2(randf_range(-4.0, 4.0), 14.0)
		var target := shard.global_position + Vector2(randf_range(-16.0, 16.0), randf_range(-14.0, 6.0))
		shard.tree_entered.connect(func() -> void:
			var tw := shard.create_tween()
			tw.set_parallel(true)
			tw.tween_property(shard, "global_position", target, 0.28).set_ease(Tween.EASE_OUT)
			tw.tween_property(shard, "rotation", randf_range(-4.0, 4.0), 0.28)
			tw.tween_property(shard, "modulate:a", 0.0, 0.28)
			tw.chain().tween_callback(shard.queue_free)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", shard)


func _play_sfx(sfx_name: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name, pitch_jitter, volume_db, 1.0)
