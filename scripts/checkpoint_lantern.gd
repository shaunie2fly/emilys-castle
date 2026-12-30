extends Area2D

const PROPS_TEX := "res://art/world/winter_props.png"
const RECT_LAMP := Rect2(64, 0, 32, 80)
const COMBAT_POPUP_SCENE := preload("res://scenes/vfx/combat_popup.tscn")

@export var winter_theme: bool = false
@export var heal_amount: int = 2

var _activated: bool = false
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var glow: Polygon2D = $LanternGlow
@onready var sparkles: CPUParticles2D = $Sparkles


func _ready() -> void:
	sprite.texture = SpriteHelper.make_atlas(PROPS_TEX, RECT_LAMP)
	if winter_theme:
		glow.color = Color(0.56, 0.88, 1.0, 0.22)
		sprite.modulate = Color.WHITE
	else:
		glow.color = Color(1.0, 0.88, 0.56, 0.18)
		sprite.modulate = Color(1.06, 0.96, 0.80, 1.0)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if not _activated:
		return
	_pulse_time += delta
	var pulse := 0.78 + 0.22 * sin(_pulse_time * 4.5)
	glow.color = Color(1.0, 0.88, 0.42, 0.38 * pulse)
	glow.scale = Vector2(pulse * 1.18, pulse * 1.18)


func _on_body_entered(body: Node) -> void:
	if _activated or GameState.is_demo_mode or not body.is_in_group("player"):
		return
	_activated = true
	var spawn_pos := global_position + Vector2(0.0, 16.0)
	if body.has_method("set_checkpoint"):
		body.set_checkpoint(spawn_pos)
	GameState.last_safe_position = spawn_pos
	sparkles.emitting = true
	var healed := false
	if heal_amount > 0 and GameState.health < GameState.max_health:
		GameState.heal_player(heal_amount)
		healed = true
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		if winter_theme:
			audio_mgr.play_sfx("xmas_chime", 0.02, -1.0, 1.0)
		else:
			audio_mgr.play_sfx("cube_star_dock", 0.02, -1.0, 1.06)
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent != null:
		var popup := COMBAT_POPUP_SCENE.instantiate()
		popup.global_position = global_position + Vector2(0.0, -34.0)
		parent.call_deferred("add_child", popup)
		popup.call_deferred("setup", "CHECKPOINT! ♥ +1" if healed else "CHECKPOINT!", Color(1.0, 0.90, 0.38, 1.0))
