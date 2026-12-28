extends Area2D

const SHEET_PATH := "res://art/items/Emily_Powerups_Spritesheet.png"
const CELL_SIZE := 512.0
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

const PICKUP_META := {
	0: { "cell": Vector2i(0, 0), "label": "STARLIGHT RUSH!", "color": Color(1.0, 0.88, 0.35, 1.0) },
	1: { "cell": Vector2i(1, 0), "label": "TRIPLE SPREAD!", "color": Color(1.0, 0.55, 0.92, 1.0) },
	2: { "cell": Vector2i(2, 0), "label": "BUBBLE SHIELD!", "color": Color(0.55, 0.95, 1.0, 1.0) },
	3: { "cell": Vector2i(3, 0), "label": "STAR MAGNET!", "color": Color(1.0, 0.82, 0.25, 1.0) },
	4: { "cell": Vector2i(0, 1), "label": "SPRINGY BOOTS!", "color": Color(1.0, 0.62, 0.85, 1.0) },
}

@export_enum("StarlightRush", "TripleSpread", "BubbleShield", "StarMagnet", "SpringyBoots") var powerup_type: int = 0

var _collected: bool = false
var _bob_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var sparkles: CPUParticles2D = $Sparkles


func _ready() -> void:
	_bob_time = randf() * TAU
	var meta: Dictionary = PICKUP_META.get(powerup_type, PICKUP_META[0])
	var cell: Vector2i = meta["cell"]
	sprite.texture = SpriteHelper.make_atlas(
		SHEET_PATH,
		Rect2(float(cell.x) * CELL_SIZE, float(cell.y) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_bob_time += delta
	sprite.position.y = sin(_bob_time * 3.6) * 2.5


func _on_body_entered(body: Node) -> void:
	if _collected or body.name != "Emily" or GameState.is_demo_mode or bool(body.get("demo_mode")):
		return
	_collected = true
	set_deferred("monitoring", false)
	sparkles.emitting = false

	var meta: Dictionary = PICKUP_META.get(powerup_type, PICKUP_META[0])
	_spawn_feedback(String(meta["label"]), meta["color"])

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if powerup_type == 4:
		GameState.unlock_springy_boots()
		if audio_mgr != null:
			if audio_mgr.has_method("play_jingle"):
				audio_mgr.play_jingle("jingle_discovery")
			elif audio_mgr.has_method("play_sfx"):
				audio_mgr.play_sfx("powerup_pickup")
		if body.has_method("trigger_victory_pose") and body.has_method("is_on_floor") and body.is_on_floor():
			body.trigger_victory_pose()
	else:
		GameState.activate_powerup(powerup_type)
		if audio_mgr != null and audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("powerup_pickup")

	GameState.rumble(0.35, 0.45, 0.12)
	queue_free()


func _spawn_feedback(label_text: String, color: Color) -> void:
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent == null:
		return
	var vfx := DUST_VFX_SCENE.instantiate()
	vfx.global_position = global_position
	parent.call_deferred("add_child", vfx)
	vfx.call_deferred("setup", "broom_sparkles", false, 0.15, color)

	var popup := COMBAT_POPUP_SCENE.instantiate()
	popup.global_position = global_position + Vector2(0.0, -16.0)
	parent.call_deferred("add_child", popup)
	popup.call_deferred("setup", label_text, color)
