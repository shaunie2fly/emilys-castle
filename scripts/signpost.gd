extends Area2D

const GROUND_TEX := "res://art/world/Ground_Tileset.png"
const RECT_SIGNPOST := Rect2(875, 844, 114, 151)

@export var title: String = "Wooden Signpost"
@export var message_lines: Array[String] = ["Welcome to the Whispering Woods!"]

var _player_in_range: Node = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	sprite.texture = SpriteHelper.make_atlas(GROUND_TEX, RECT_SIGNPOST)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt_label.visible = false


func _process(_delta: float) -> void:
	var can_read: bool = _player_in_range != null and not GameState.dialogue_active
	prompt_label.visible = can_read
	if can_read and GameState.is_interact_just_pressed(_player_in_range):
		read_sign()


func read_sign() -> void:
	if not GameState.dialogue_active and not message_lines.is_empty():
		GameState.request_dialogue(title, message_lines)


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily":
		_player_in_range = body


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		prompt_label.visible = false
