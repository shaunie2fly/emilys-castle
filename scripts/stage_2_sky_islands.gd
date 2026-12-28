extends Node2D

var _barrier_active: bool = false

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Emily/Camera2D
@onready var rainbow_king: CharacterBody2D = get_node_or_null("RainbowKingBoss")
@onready var boss_barrier_col: CollisionShape2D = get_node_or_null("BossArenaBarrier/CollisionShape2D")
@onready var boss_barrier_vis: ColorRect = get_node_or_null("BossArenaBarrier/PrismWall")
@onready var castle_gate: Node2D = get_node_or_null("EmilysCastleGate")


func _ready() -> void:
	GameState.is_demo_mode = false
	GameState.start_stage(2, 3)
	GameState.cubes_changed.connect(_on_cubes_changed)
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	hud.show_stage_banner("★ STAGE 2: SKY ISLANDS ★")

	camera.limit_left = 0
	camera.limit_top = -180
	camera.limit_right = 3600
	camera.limit_bottom = 270
	_set_barrier_active(false)

	if rainbow_king != null:
		rainbow_king.boss_activated.connect(_on_boss_activated)
		rainbow_king.boss_defeated.connect(_on_boss_defeated)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("sky_islands")


func _physics_process(_delta: float) -> void:
	if _barrier_active and is_instance_valid(emily) and is_instance_valid(rainbow_king):
		if emily.global_position.x < 3150.0:
			_set_barrier_active(false)
			camera.limit_left = 0
			camera.limit_right = 3600
			if rainbow_king.has_method("reset_to_dormant"):
				rainbow_king.reset_to_dormant()
			var audio_mgr := get_node_or_null("/root/AudioManager")
			if audio_mgr != null and audio_mgr.has_method("play_music"):
				audio_mgr.play_music("sky_islands", 0.5)


func _set_barrier_active(active: bool) -> void:
	_barrier_active = active
	if boss_barrier_col != null:
		boss_barrier_col.set_deferred("disabled", not active)
	if boss_barrier_vis != null:
		boss_barrier_vis.visible = active


func _on_boss_activated() -> void:
	_set_barrier_active(true)
	camera.limit_left = 3168
	camera.limit_right = 3600
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("boss_rainbow_king", 0.35)
	if is_instance_valid(hud):
		hud.show_toast("★ BOSS: THE RAINBOW KING! ★")


func _on_boss_defeated(_boss_pos: Vector2) -> void:
	_set_barrier_active(false)
	camera.limit_left = 0
	camera.limit_right = 3600
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("sky_islands", 0.9)
	if castle_gate != null and castle_gate.has_method("mark_boss_defeated"):
		castle_gate.mark_boss_defeated()
	if is_instance_valid(hud):
		hud.show_toast("The Rainbow King fell! Emily's Castle is open!")


func _on_cubes_changed(collected: int, required: int) -> void:
	if collected > 0 and collected < required:
		hud.show_toast("Magic Cube shattered! (%d / %d)" % [collected, required])
