extends Area2D

const VFX_SHEET_PATH := "res://art/items/honey_pollen_vfx.png"
const FADE_TIME := 1.5

@export var duration: float = 10.0

var _time_left: float = 10.0
var _pulse_time: float = 0.0
var _base_scale: Vector2 = Vector2(0.45, 0.36)

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group("honey_puddles")
	_time_left = duration
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(64, 0, 64, 64))
	sprite.scale = _base_scale
	body_entered.connect(_on_body_entered)


func refresh_duration(new_dur: float = 10.0) -> void:
	duration = new_dur
	_time_left = new_dur
	modulate.a = 1.0
	sprite.scale = _base_scale * Vector2(1.12, 0.90)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return

	if _time_left <= FADE_TIME:
		var frac := clampf(_time_left / FADE_TIME, 0.0, 1.0)
		modulate.a = frac
		sprite.scale = _base_scale * lerpf(0.32, 1.0, frac)
	else:
		var pulse := 1.0 + 0.05 * sin(_pulse_time * 4.0)
		sprite.scale = Vector2(_base_scale.x * pulse, _base_scale.y * (2.0 - pulse))

	for body in get_overlapping_bodies():
		_try_stick(body)


func _on_body_entered(body: Node) -> void:
	_try_stick(body)


func _try_stick(body: Node) -> void:
	if _time_left <= 0.05:
		return
	if body.is_in_group("player") and body.has_method("apply_sticky_honey"):
		body.apply_sticky_honey(10.0)
