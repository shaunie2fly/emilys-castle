extends StaticBody2D

const GROUND_TEX := "res://art/world/ground_tiles_24.png"
const WINTER_TEX := "res://art/world/winter_tiles_24.png"
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const POWERUP_PICKUP_SCENE := preload("res://scenes/items/powerup_pickup.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export var winter_theme: bool = false
@export var star_count: int = 5
@export var bonus_powerup_type: int = 1

var _broken: bool = false
var _hint_cd: float = 0.0
var _time: float = 0.0
var _flash_tween: Tween

@onready var sprite_top: Sprite2D = $TileTop
@onready var sprite_bot: Sprite2D = $TileBot
@onready var glint: Polygon2D = $Glint


func _ready() -> void:
	add_to_group("breakable")
	add_to_group("secret_walls")
	var tex_path := WINTER_TEX if winter_theme else GROUND_TEX
	var atlas := SpriteHelper.make_atlas(tex_path, Rect2(144, 72, 24, 24))
	sprite_top.texture = atlas
	sprite_bot.texture = atlas


func _process(delta: float) -> void:
	if _broken:
		return
	_time += delta
	if _hint_cd > 0.0:
		_hint_cd = maxf(0.0, _hint_cd - delta)
	var tw := pow(0.5 + 0.5 * sin(_time * 3.8), 2.5)
	glint.scale = Vector2.ONE * (0.35 + 0.85 * tw)
	glint.modulate.a = 0.2 + 0.8 * tw


func take_damage(amount: int = 1) -> void:
	take_hit_info({"damage": amount, "is_charged": false, "breaks_guard": false})


func take_hit(hit_or_dmg: Variant = 1, _from_x: float = 0.0) -> String:
	if hit_or_dmg is Dictionary:
		return take_hit_info(hit_or_dmg)
	return take_hit_info({"damage": int(hit_or_dmg), "is_charged": false, "breaks_guard": false})


func take_hit_info(hit_info: Dictionary) -> String:
	if _broken:
		return "ignored"
	var is_charged: bool = bool(hit_info.get("is_charged", false))
	var breaks_guard: bool = bool(hit_info.get("breaks_guard", false))
	if not is_charged and not breaks_guard:
		_flash_block()
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("guard_block", 0.06, -1.0, 1.0)
		if _hint_cd <= 0.0:
			_hint_cd = 1.6
			_spawn_popup("CHARGE SHOT!", Color(1.0, 0.88, 0.36, 1.0))
		return "blocked"

	_broken = true
	GameState.stage_secrets_found += 1
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("cube_shatter", 0.04, -1.0, 1.0)
		if audio_mgr.has_method("play_jingle"):
			audio_mgr.play_jingle("jingle_discovery", -3.0, -4.0)
	_spawn_popup("★ SECRET FOUND! ★", Color(1.0, 0.92, 0.34, 1.0))
	_spawn_loot()
	_spawn_shards()
	queue_free()
	return "broken"


func _flash_block() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	modulate = Color(1.35, 1.28, 0.95, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, 0.14)


func _spawn_loot() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	for i in star_count:
		var star := GOLDEN_STAR_SCENE.instantiate()
		star.global_position = global_position + Vector2(randf_range(-8.0, 8.0), randf_range(-10.0, 8.0))
		parent.call_deferred("add_child", star)
		var ang := lerpf(-2.4, -0.74, float(i) / float(maxi(1, star_count - 1)))
		star.call_deferred("launch", Vector2(cos(ang) * randf_range(80.0, 130.0), sin(ang) * randf_range(145.0, 190.0)))
	if bonus_powerup_type >= 0:
		var pu := POWERUP_PICKUP_SCENE.instantiate()
		pu.powerup_type = bonus_powerup_type
		pu.global_position = global_position + Vector2(0.0, -8.0)
		parent.call_deferred("add_child", pu)


func _spawn_shards() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var col := Color(0.84, 0.94, 1.0, 0.95) if winter_theme else Color(0.68, 0.56, 0.44, 0.95)
	for i in 8:
		var shard := Polygon2D.new()
		shard.z_index = 5
		shard.color = col if (i % 2 == 0) else Color(1.0, 0.92, 0.46, 0.95)
		shard.polygon = PackedVector2Array([-3, -2, 3, -2, 2, 3, -2, 2])
		shard.global_position = global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-16.0, 16.0))
		var target := shard.global_position + Vector2(randf_range(-34.0, 34.0), randf_range(-28.0, 18.0))
		shard.tree_entered.connect(func() -> void:
			var tw := shard.create_tween()
			tw.set_parallel(true)
			tw.tween_property(shard, "global_position", target, 0.36).set_ease(Tween.EASE_OUT)
			tw.tween_property(shard, "rotation", randf_range(-5.0, 5.0), 0.36)
			tw.tween_property(shard, "modulate:a", 0.0, 0.36)
			tw.chain().tween_callback(shard.queue_free)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", shard)


func _spawn_popup(text: String, color: Color) -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0.0, -28.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
