extends CharacterBody2D

const GRAVITY := 650.0

var _collected: bool = false
var _bounced: bool = false
var _pickup_delay: float = 0.2

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var pickup_area: Area2D = $PickupArea


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "sparkle",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 10.0,
			"loop": true,
		},
	])
	sprite.play("sparkle")
	velocity = Vector2(randf_range(-42.0, 42.0), -165.0)
	pickup_area.body_entered.connect(_on_pickup_body_entered)


func _physics_process(delta: float) -> void:
	if _collected:
		return
	if _pickup_delay > 0.0:
		_pickup_delay = maxf(0.0, _pickup_delay - delta)
		if _pickup_delay <= 0.0:
			for body in pickup_area.get_overlapping_bodies():
				_try_collect(body)
				if _collected:
					return

	if not is_on_floor():
		velocity.y += GRAVITY * delta
	move_and_slide()

	if is_on_floor():
		if not _bounced:
			_bounced = true
			velocity.y = -55.0
			velocity.x *= 0.45
		else:
			velocity.x = move_toward(velocity.x, 0.0, 220.0 * delta)


func _on_pickup_body_entered(body: Node) -> void:
	if _collected or _pickup_delay > 0.0:
		return
	_try_collect(body)


func _try_collect(body: Node) -> void:
	if _collected or body.name != "Emily":
		return
	_collected = true
	GameState.heal_player(2)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("fruit_heal")
	pickup_area.set_deferred("monitoring", false)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2(0.16, 0.16), 0.14)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(queue_free)
