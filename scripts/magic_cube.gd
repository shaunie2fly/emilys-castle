extends StaticBody2D

const SHEET_PATH := "res://art/items/Magic_Cube_Revised_Spritesheet.png"
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")

@export var max_hp: int = 3

var hp: int = 3
var is_shattering: bool = false

var _base_scale: Vector2 = Vector2(0.13, 0.13)
var _hover_time: float = 0.0
var _flash_tween: Tween
var _recoil_tween: Tween

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("breakable")
	hp = max_hp
	_base_scale = sprite.scale
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "idle_spin",
			"texture_path": SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [0, 1, 2, 3, 4, 5, 6, 7],
			"fps": 9.0,
			"loop": true,
		},
		{
			"name": "crack_1",
			"texture_path": SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [8],
			"fps": 10.0,
			"loop": false,
		},
		{
			"name": "crack_2",
			"texture_path": SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [9],
			"fps": 10.0,
			"loop": false,
		},
		{
			"name": "overcharge",
			"texture_path": SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [10, 11],
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "shatter",
			"texture_path": SHEET_PATH,
			"cols": 4,
			"rows": 4,
			"indices": [12, 13, 14, 15],
			"fps": 14.0,
			"loop": false,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle_spin")


func _process(delta: float) -> void:
	if is_shattering:
		sprite.position = Vector2.ZERO
		return
	_hover_time += delta
	var bob_y := sin(_hover_time * 3.0) * 2.0
	if hp == 1:
		sprite.position = Vector2(
			sin(_hover_time * 42.0) * 0.9,
			bob_y + cos(_hover_time * 53.0) * 0.6
		)
	else:
		sprite.position = Vector2(0.0, bob_y)


func take_hit_info(hit_info: Dictionary) -> String:
	return take_hit(hit_info)


func take_hit(hit_info_or_damage: Variant, _from_x: float = 0.0) -> String:
	if is_shattering:
		return "ignored"

	var dmg: int = 1
	var is_charged: bool = false
	if hit_info_or_damage is Dictionary:
		dmg = int(hit_info_or_damage.get("damage", 1))
		is_charged = bool(hit_info_or_damage.get("is_charged", false))
	else:
		dmg = int(hit_info_or_damage)

	if is_charged or dmg >= 3:
		hp = 0
		_shatter()
		return "shattered"

	hp = maxi(0, hp - dmg)
	_play_recoil_feedback()
	_play_sfx("bolt_impact")

	if hp <= 0:
		_shatter()
		return "shattered"
	if hp == 1:
		_play_sfx("cube_crack_2")
		sprite.play("crack_2")
	elif hp == 2:
		_play_sfx("cube_crack_1")
		sprite.play("crack_1")
	return "cracked"


func take_damage(amount: int = 1) -> void:
	take_hit({"damage": amount, "is_charged": false})


func _play_recoil_feedback() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(1.5, 1.45, 1.1, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)

	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	sprite.scale = Vector2(_base_scale.x * 1.18, _base_scale.y * 0.84)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(sprite, "scale", _base_scale, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spawn_spark(0.09)


func _shatter() -> void:
	if is_shattering:
		return
	is_shattering = true
	collision_shape.set_deferred("disabled", true)
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if _recoil_tween and _recoil_tween.is_valid():
		_recoil_tween.kill()
	sprite.scale = _base_scale
	sprite.position = Vector2.ZERO
	sprite.modulate = Color.WHITE

	_shake_camera(2.5, 0.14)
	_play_sfx("cube_overcharge")
	GameState.trigger_hitstop(0.045)
	sprite.play("overcharge")


func _on_animation_finished() -> void:
	if not is_shattering:
		return
	if sprite.animation == "overcharge":
		_play_sfx("cube_shatter")
		GameState.rumble(0.55, 0.85, 0.20)
		var screen_pos: Vector2 = get_global_transform_with_canvas().origin
		GameState.collect_cube(screen_pos)
		_spawn_popup("STAR CUBE!", Color(1.0, 0.9, 0.3, 1.0))
		sprite.play("shatter")
	elif sprite.animation == "shatter":
		queue_free()


func _spawn_spark(vfx_scale: float) -> void:
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = global_position
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		vfx.free()
		return
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", "broom_sparkles", false, vfx_scale)


func _spawn_popup(text: String, color: Color) -> void:
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0, -28)
	popup.scale = Vector2(0.85, 0.85)
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		popup.free()
		return
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)


func _shake_camera(intensity: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("main_camera")
	if cam != null and cam.has_method("shake"):
		cam.shake(intensity, duration)


func _play_sfx(sfx_name: String) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx(sfx_name)