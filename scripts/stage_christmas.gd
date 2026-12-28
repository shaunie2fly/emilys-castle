extends Node2D

@export var demo_background: bool = false

var _barrier_active: bool = false

@onready var emily: CharacterBody2D = $Emily
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Emily/Camera2D
@onready var grinch_boss: CharacterBody2D = get_node_or_null("HolidayGrinchBoss")
@onready var boss_barrier: StaticBody2D = get_node_or_null("BossArenaBarrier")
@onready var boss_barrier_col: CollisionShape2D = get_node_or_null("BossArenaBarrier/CollisionShape2D")
@onready var boss_barrier_vis: ColorRect = get_node_or_null("BossArenaBarrier/IceWall")
@onready var exit_gate: Area2D = get_node_or_null("StageExitGate")


func _ready() -> void:
	camera.limit_left = 0
	camera.limit_top = -120
	camera.limit_right = 3120
	camera.limit_bottom = 270

	_set_barrier_active(false)

	if demo_background:
		emily.demo_mode = true
		if is_instance_valid(hud):
			hud.queue_free()
		return

	GameState.is_demo_mode = false
	GameState.start_stage(3, 3)
	GameState.cubes_changed.connect(_on_cubes_changed)
	emily.broom_toggled.connect(hud.update_broom)
	hud.update_broom(emily.is_flying)
	hud.show_stage_banner("★ BONUS: STARLIGHT SNOW VILLAGE ★")

	if grinch_boss != null:
		grinch_boss.boss_activated.connect(_on_boss_activated)
		grinch_boss.boss_defeated.connect(_on_boss_defeated)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("winter_wonderland")


func _physics_process(_delta: float) -> void:
	if _barrier_active and is_instance_valid(emily) and is_instance_valid(grinch_boss):
		if emily.global_position.x < 2520.0:
			_set_barrier_active(false)
			camera.limit_left = 0
			camera.limit_right = 3120
			if grinch_boss.has_method("reset_to_dormant"):
				grinch_boss.reset_to_dormant()
			var audio_mgr := get_node_or_null("/root/AudioManager")
			if audio_mgr != null and audio_mgr.has_method("play_music"):
				audio_mgr.play_music("winter_wonderland", 0.5)


func _set_barrier_active(active: bool) -> void:
	_barrier_active = active
	if boss_barrier_col != null:
		boss_barrier_col.set_deferred("disabled", not active)
	if boss_barrier_vis != null:
		boss_barrier_vis.visible = active


func _on_boss_activated() -> void:
	_set_barrier_active(true)
	camera.limit_left = 2544
	camera.limit_right = 3100
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("boss_grinch", 0.35)
	if is_instance_valid(hud):
		hud.show_toast("★ BOSS: THE HOLIDAY GRINCH! ★")


func _on_boss_defeated(_boss_pos: Vector2) -> void:
	_set_barrier_active(false)
	camera.limit_left = 0
	camera.limit_right = 3120
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_music"):
		audio_mgr.play_music("winter_wonderland", 0.9)
	if exit_gate != null and exit_gate.has_method("mark_boss_defeated"):
		exit_gate.mark_boss_defeated()
	if is_instance_valid(hud):
		hud.show_toast("The Grinch fled! North Pole Archway unlocked!")


func _on_cubes_changed(collected: int, required: int) -> void:
	if collected > 0 and collected < required:
		hud.show_toast("Holiday Cube shattered! (%d / %d)" % [collected, required])
