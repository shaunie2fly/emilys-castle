extends Area2D

const STAR_SHEET_PATH := "res://art/items/Collectible_Golden_Star_Spritesheet.png"

var collected: bool = false
var _bob_time: float = 0.0
var _base_y: float = 0.0
var _velocity: Vector2 = Vector2.ZERO
var _launched: bool = false
var _pickup_delay: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var ambient_sparkles: CPUParticles2D = $AmbientSparkles


static func build_star_sprite_frames() -> SpriteFrames:
	return SpriteHelper.build_sprite_frames([
		{
			"name": "idle_spin",
			"texture_path": STAR_SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [0, 1, 2, 3, 4, 5, 6, 7],
			"fps": 9.0,
			"loop": true,
		},
		{
			"name": "pickup_pop",
			"texture_path": STAR_SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [8],
			"fps": 12.0,
			"loop": false,
		},
		{
			"name": "fly_trail",
			"texture_path": STAR_SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [9, 10, 11],
			"fps": 14.0,
			"loop": true,
		},
		{
			"name": "hud_burst",
			"texture_path": STAR_SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [12, 13, 14, 15],
			"fps": 15.0,
			"loop": false,
		},
	])


func _ready() -> void:
	sprite.sprite_frames = build_star_sprite_frames()
	sprite.play("idle_spin")
	sprite.frame = randi() % 8
	_base_y = position.y
	_bob_time = randf() * TAU
	body_entered.connect(_on_body_entered)


func launch(vel: Vector2) -> void:
	_velocity = vel
	_launched = true
	_pickup_delay = 0.25


func _process(delta: float) -> void:
	if collected:
		return
	if _pickup_delay > 0.0:
		_pickup_delay = maxf(0.0, _pickup_delay - delta)
		if _pickup_delay <= 0.0:
			for body in get_overlapping_bodies():
				_try_collect(body)
				if collected:
					return

	if _pickup_delay <= 0.0 and GameState.has_powerup(GameState.TimedPowerup.STAR_MAGNET) and not GameState.is_demo_mode:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var to_player := player.global_position - global_position
			var dist := to_player.length()
			if dist <= 110.0:
				_launched = false
				sprite.position.y = 0.0
				if dist <= 10.0:
					_try_collect(player)
					return
				var pull_speed := lerpf(160.0, 340.0, clampf(1.0 - dist / 110.0, 0.0, 1.0))
				global_position += to_player.normalized() * pull_speed * delta
				return

	if _launched:
		position += _velocity * delta
		_velocity.y += 420.0 * delta
		_velocity.x = move_toward(_velocity.x, 0.0, 90.0 * delta)
		if position.y >= _base_y and _velocity.y > 0.0:
			position.y = _base_y
			_launched = false
			_velocity = Vector2.ZERO
	else:
		_bob_time += delta
		sprite.position.y = sin(_bob_time * 3.5) * 2.5


func _on_body_entered(body: Node) -> void:
	if collected or _pickup_delay > 0.0:
		return
	_try_collect(body)


func _try_collect(body: Node) -> void:
	if collected or body.name != "Emily":
		return
	collected = true
	set_deferred("monitoring", false)
	ambient_sparkles.emitting = false
	var screen_pos: Vector2 = get_global_transform_with_canvas().origin
	GameState.add_star(1, true, screen_pos)
	_play_sfx("star_touch")
	queue_free()


func _play_sfx(sfx_name: String) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name)
