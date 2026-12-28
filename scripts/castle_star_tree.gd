extends Area2D

signal star_restored

var is_restored: bool = false
var _player_in_range: Node = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "empty",
			"texture_path": "res://art/world/Castle_Star_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 0,
			"fps": 4.0,
			"loop": true,
		},
		{
			"name": "place_star",
			"texture_path": "res://art/world/Castle_Star_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 1,
			"fps": 6.0,
			"loop": false,
		},
		{
			"name": "lit",
			"texture_path": "res://art/world/Castle_Star_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"fps": 6.0,
			"loop": false,
		},
		{
			"name": "radiant",
			"texture_path": "res://art/world/Castle_Star_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 8.0,
			"loop": true,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	sprite.play("empty")
	prompt_label.visible = false


func _process(_delta: float) -> void:
	var can_use: bool = _player_in_range != null and not GameState.dialogue_active
	prompt_label.visible = can_use
	if can_use:
		var can_restore: bool = GameState.has_main_star or GameState.cubes_collected >= GameState.cubes_required
		if is_restored:
			prompt_label.text = "[E] Admire"
		elif can_restore:
			prompt_label.text = "[E] Place Star"
		else:
			prompt_label.text = "[E] Inspect"
		if GameState.is_interact_just_pressed(_player_in_range):
			interact(_player_in_range)


func interact(emily: Node) -> bool:
	if emily == null:
		return false

	if is_restored:
		if not GameState.dialogue_active:
			GameState.request_dialogue("Castle Star Tree", [
				"The Castle Star Tree shines brightly over Emily's Castle!",
			])
		return false

	if not (GameState.has_main_star or GameState.cubes_collected >= GameState.cubes_required):
		if not GameState.dialogue_active:
			GameState.request_dialogue("Castle Star Tree", [
				"The Castle Star Tree is dark without its Main Magic Star.",
				"Shatter all Magic Cubes to free the stars and restore the tree!",
			])
		return false

	is_restored = true
	prompt_label.visible = false
	sprite.play("place_star")
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("cube_all_unlocked")
		if audio_mgr.has_method("play_jingle"):
			audio_mgr.play_jingle("jingle_victory", -2.0, -24.0)
	star_restored.emit()
	if not GameState.dialogue_active:
		GameState.request_dialogue("Castle Star Tree", [
			"You restored the Castle Star Tree! Starlight fills Emily's Castle once again!",
		])
	return true


func _on_animation_finished() -> void:
	if sprite.animation == "place_star":
		sprite.play("lit")
	elif sprite.animation == "lit":
		sprite.play("radiant")


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily":
		_player_in_range = body


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		prompt_label.visible = false
