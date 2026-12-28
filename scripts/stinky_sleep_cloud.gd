extends Area2D

const VFX_SHEET_PATH := "res://art/items/water_twins_vfx.png"
const FADE_TIME := 0.45

@export var duration: float = 1.6

var _time_left: float = 1.6
var _pulse_time: float = 0.0
var _base_scale: Vector2 = Vector2(0.46, 0.46)

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_time_left = duration
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(64, 0, 64, 64))
	sprite.scale = _base_scale * 0.65
	var tw := create_tween()
	tw.tween_property(sprite, "scale", _base_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return

	if _time_left <= FADE_TIME:
		var frac := clampf(_time_left / FADE_TIME, 0.0, 1.0)
		modulate.a = frac
		sprite.scale = _base_scale * lerpf(1.25, 1.0, frac)
	else:
		var pulse := 1.0 + 0.06 * sin(_pulse_time * 5.0)
		sprite.scale = _base_scale * pulse
		for body in get_overlapping_bodies():
			_try_sleep(body)


func _on_body_entered(body: Node) -> void:
	_try_sleep(body)


func _try_sleep(body: Node) -> void:
	if _time_left <= FADE_TIME:
		return
	if body.is_in_group("player") and body.has_method("apply_sleepy"):
		body.apply_sleepy(10.0)
