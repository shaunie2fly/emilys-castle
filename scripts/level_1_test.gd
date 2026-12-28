extends Node2D

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var moat_hazard: Area2D = $MoatHazard


func _ready() -> void:
	GameState.reset_level_state()
	GameState.cubes_changed.connect(_on_cubes_changed)
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	moat_hazard.body_entered.connect(_on_moat_entered)


func _on_cubes_changed(collected: int, required: int) -> void:
	if collected >= required:
		hud.show_toast("All %d Magic Cubes shattered! Emily's Castle gate is open!" % required)
	elif collected > 0:
		hud.show_toast("Magic Cube shattered! (%d / %d)" % [collected, required])


func _on_moat_entered(body: Node) -> void:
	if body == emily and emily.has_method("respawn_from_hazard"):
		emily.respawn_from_hazard()
		hud.show_toast("Splash! Hop or broom-glide across the moat!")
