extends Area2D

const PROPS_TEX := "res://art/world/winter_props.png"
const RECT_COCOA := Rect2(312, 128, 32, 32)
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

var _bob_time: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_base_y = position.y
	sprite.texture = SpriteHelper.make_atlas(PROPS_TEX, RECT_COCOA)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_bob_time += delta
	position.y = _base_y + sin(_bob_time * 3.4) * 2.5


func _on_body_entered(body: Node) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	set_deferred("monitoring", false)
	GameState.heal_player(2)
	GameState.add_magic(35.0)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("fruit_heal", 0.04, 0.0, 1.0)
	_spawn_popup("WARM COCOA!", Color(1.0, 0.88, 0.45, 1.0))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2(1.1, 1.1), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(queue_free)


func _spawn_popup(text: String, color: Color) -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0.0, -14.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", text, color)
