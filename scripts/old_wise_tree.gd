extends Area2D

var has_met_player: bool = false
var upgraded_wand: bool = false
var _player_in_range: Node = null
var _is_talking: bool = false
var _pending_reward: String = ""

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "idle",
			"texture_path": "res://art/characters/Old_Wise_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 0,
			"fps": 4.0,
			"loop": true,
		},
		{
			"name": "talk",
			"texture_path": "res://art/characters/Old_Wise_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 1,
			"fps": 8.0,
			"loop": true,
		},
		{
			"name": "give",
			"texture_path": "res://art/characters/Old_Wise_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"fps": 8.0,
			"loop": false,
		},
		{
			"name": "celebrate",
			"texture_path": "res://art/characters/Old_Wise_Tree_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 8.0,
			"loop": true,
		},
	])
	sprite.animation_finished.connect(_on_animation_finished)
	GameState.dialogue_state_changed.connect(_on_dialogue_state_changed)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	sprite.play("idle")
	prompt_label.visible = false


func _process(_delta: float) -> void:
	var can_talk: bool = _player_in_range != null and not GameState.dialogue_active
	prompt_label.visible = can_talk
	if can_talk and GameState.is_interact_just_pressed(_player_in_range):
		interact()


func interact() -> void:
	if GameState.dialogue_active:
		return
	_is_talking = true
	_pending_reward = ""

	if GameState.cubes_collected >= GameState.cubes_required:
		sprite.play("celebrate")
		if not upgraded_wand:
			upgraded_wand = true
			_pending_reward = "comet_wand"
			GameState.request_dialogue("Old Wise Tree", [
				"Splendid work, Emily! You shattered all 3 Magic Cubes!",
				"The Forest Archway to the east is now unlocked, leading into the Mossy Ruins & Sky Islands!",
				"Before you head onward, accept my Starlight Upgrade — your Star Wand now fires powerful Comet Bolts!",
			])
		else:
			GameState.request_dialogue("Old Wise Tree", [
				"The Forest Archway stands open to the east! Your lost Magic Broom awaits in the Mossy Ruins ahead.",
			])
		return

	sprite.play("talk")
	if not has_met_player:
		has_met_player = true
		_pending_reward = "golden_heart"
		GameState.request_dialogue("Old Wise Tree", [
			"Oh, Emily! Mischievous Rainbow Monsters stole the Castle's Main Magic Star and locked the castle gate!",
			"They sealed starlight inside Magic Cubes across the woods and sky islands. Blast the 3 cubes here with your Star Wand [Z / J]!",
			"Take this Golden Bonus Heart shield to keep you safe — your lost Magic Broom lies ahead in Stage 2!",
		])
	else:
		var remaining := GameState.cubes_required - GameState.cubes_collected
		if not GameState.has_golden_heart:
			_pending_reward = "golden_heart"
			GameState.request_dialogue("Old Wise Tree", [
				"Only %d Magic Cube(s) left in the Whispering Woods!" % remaining,
				"Your Golden Bonus Heart popped earlier — let me refresh your cozy shield!",
			])
		else:
			GameState.request_dialogue("Old Wise Tree", [
				"Only %d Magic Cube(s) left in the Whispering Woods!" % remaining,
				"Check the grassy ledges and upper wooden platforms, and pick fruit from bushes if you need hearts.",
			])


func _on_dialogue_state_changed(is_open: bool) -> void:
	if is_open or not _is_talking:
		return
	_is_talking = false
	if _pending_reward == "golden_heart":
		_pending_reward = ""
		GameState.grant_golden_heart()
		sprite.play("give")
	elif _pending_reward == "comet_wand":
		_pending_reward = ""
		GameState.unlock_comet_wand()
		sprite.play("celebrate")
	elif GameState.cubes_collected >= GameState.cubes_required:
		sprite.play("celebrate")
	else:
		sprite.play("idle")


func _on_animation_finished() -> void:
	if sprite.animation == "give" and not _is_talking:
		sprite.play("celebrate" if GameState.cubes_collected >= GameState.cubes_required else "idle")


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily":
		_player_in_range = body


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		prompt_label.visible = false
