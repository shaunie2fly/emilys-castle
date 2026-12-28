extends Area2D

const CASTLE_TEX := "res://art/world/Castle_Tileset.png"
const RECT_CHEST := Rect2(727, 901, 123, 93)
const GOLDEN_STAR_SCENE := preload("res://scenes/items/golden_star.tscn")
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const POWERUP_PICKUP_SCENE := preload("res://scenes/items/powerup_pickup.tscn")

@export_enum("None", "StarlightRush", "TripleSpread", "BubbleShield", "StarMagnet") var bonus_powerup_drop: int = 0

var is_opened: bool = false
var _player_in_range: Node = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.texture = SpriteHelper.make_atlas(CASTLE_TEX, RECT_CHEST)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt_label.visible = false


func _process(_delta: float) -> void:
	var can_open: bool = not is_opened and _player_in_range != null and not GameState.dialogue_active
	prompt_label.visible = can_open
	if can_open and GameState.is_interact_just_pressed(_player_in_range):
		open_chest()


func on_wand_hit() -> bool:
	return open_chest()


func open_chest() -> bool:
	if is_opened:
		return false
	is_opened = true
	prompt_label.visible = false
	sprite.modulate = Color(0.82, 0.78, 0.72, 1.0)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("chest_open")

	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(0.25, 0.19), 0.08)
	tw.tween_property(sprite, "scale", Vector2(0.22, 0.22), 0.10)

	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent != null:
		var vfx := DUST_VFX_SCENE.instantiate()
		vfx.global_position = global_position + Vector2(0, -8)
		parent.call_deferred("add_child", vfx)
		vfx.call_deferred("setup", "broom_sparkles", false, 0.16)

		for vx in [-55.0, 0.0, 55.0]:
			var star := GOLDEN_STAR_SCENE.instantiate()
			star.global_position = global_position + Vector2(0, -10)
			parent.call_deferred("add_child", star)
			star.call_deferred("launch", Vector2(vx, -150.0))

		if bonus_powerup_drop > 0:
			var pu := POWERUP_PICKUP_SCENE.instantiate()
			pu.powerup_type = bonus_powerup_drop - 1
			pu.global_position = global_position + Vector2(0, -20)
			parent.call_deferred("add_child", pu)

	if not GameState.has_golden_heart:
		GameState.grant_golden_heart()
	return true


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily":
		_player_in_range = body


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		prompt_label.visible = false
