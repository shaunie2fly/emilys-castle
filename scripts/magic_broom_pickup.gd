extends Area2D

const CASTLE_TEX := "res://art/world/Castle_Tileset.png"
const RECT_PEDESTAL := Rect2(896, 901, 82, 92)
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")

var _picked_up: bool = false
var _bob_time: float = 0.0
var _base_broom_y: float = -22.0
var _player_in_range: Node = null

@onready var pedestal: Sprite2D = $Pedestal
@onready var broom_sprite: AnimatedSprite2D = $BroomSprite
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	pedestal.texture = SpriteHelper.make_atlas(CASTLE_TEX, RECT_PEDESTAL)
	broom_sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "float",
			"texture_path": "res://art/characters/Magic_Broom_And_Emily_Flying_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 0,
			"fps": 6.0,
			"loop": true,
		},
	])
	broom_sprite.play("float")
	_base_broom_y = broom_sprite.position.y
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if GameState.has_broom:
		_picked_up = true
		broom_sprite.visible = false
		prompt_label.visible = false
		monitoring = false


func _process(delta: float) -> void:
	if _picked_up:
		return
	_bob_time += delta
	broom_sprite.position.y = _base_broom_y + sin(_bob_time * 3.0) * 3.0
	if _player_in_range != null and Input.is_action_just_pressed("interact"):
		_collect(_player_in_range)


func _on_body_entered(body: Node) -> void:
	if not _picked_up and body.name == "Emily":
		_player_in_range = body
		_collect(body)


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null


func _collect(emily: Node) -> void:
	if _picked_up:
		return
	_picked_up = true
	set_deferred("monitoring", false)
	broom_sprite.visible = false
	prompt_label.visible = false

	GameState.has_broom = true
	GameState.magic = GameState.max_magic
	GameState.magic_changed.emit(GameState.magic, GameState.max_magic)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("broom_mount")
		if audio_mgr.has_method("play_jingle"):
			audio_mgr.play_jingle("jingle_discovery")

	if emily != null and emily.has_method("trigger_victory_pose"):
		emily.trigger_victory_pose()

	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	if parent != null:
		var vfx := DUST_VFX_SCENE.instantiate()
		vfx.global_position = global_position + Vector2(0, -20)
		parent.call_deferred("add_child", vfx)
		vfx.call_deferred("setup", "broom_sparkles", false, 0.18)

	GameState.request_dialogue("Magic Broom", [
		"You found your Magic Broom! Press [B] or [Shift] to soar across the sky islands — land on platforms to recharge your Magic Bar.",
	])
