extends Area2D

const MAGIC_FRUIT_SCENE := preload("res://scenes/items/magic_fruit.tscn")

var fruit_count: int = 4
var _player_in_range: Node = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "full",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 0,
			"fps": 5.0,
			"loop": true,
		},
		{
			"name": "rustle",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 1,
			"fps": 12.0,
			"loop": false,
		},
		{
			"name": "stage_3",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"frames": [3],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "stage_2",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"frames": [2],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "stage_1",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"frames": [1],
			"fps": 4.0,
			"loop": false,
		},
		{
			"name": "empty",
			"texture_path": "res://art/items/Magic_Fruit_Bush_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"frames": [0],
			"fps": 4.0,
			"loop": false,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	sprite.play("full")
	prompt_label.visible = false


func _process(_delta: float) -> void:
	var can_pick: bool = fruit_count > 0 and _player_in_range != null and not GameState.dialogue_active
	prompt_label.visible = can_pick
	if can_pick and GameState.is_interact_just_pressed(_player_in_range):
		interact()


func interact() -> bool:
	return _drop_fruit()


func on_wand_hit() -> bool:
	return _drop_fruit()


func _drop_fruit() -> bool:
	if fruit_count <= 0:
		return false
	fruit_count -= 1
	if fruit_count == 0:
		prompt_label.visible = false
	sprite.play("rustle")
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("bush_rustle", 0.08)

	var fruit := MAGIC_FRUIT_SCENE.instantiate()
	fruit.global_position = global_position + Vector2(0, -10)
	var parent := get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.call_deferred("add_child", fruit)
	return true


func _on_animation_finished() -> void:
	if sprite.animation == "rustle":
		if fruit_count >= 4:
			sprite.play("full")
		elif fruit_count == 3:
			sprite.play("stage_3")
		elif fruit_count == 2:
			sprite.play("stage_2")
		elif fruit_count == 1:
			sprite.play("stage_1")
		else:
			sprite.play("empty")


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily":
		_player_in_range = body


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		prompt_label.visible = false
