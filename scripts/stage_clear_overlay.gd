extends CanvasLayer

const INPUT_GRACE_SEC := 0.65

var _target_scene: String = "res://scenes/ui/title_screen.tscn"
var _grace_timer: float = INPUT_GRACE_SEC
var _time: float = 0.0
var _leaving: bool = false

@onready var subtitle_label: Label = $Backdrop/Card/VBox/SubtitleLabel
@onready var stars_value: Label = $Backdrop/Card/VBox/Stats/StarsRow/Value
@onready var cubes_value: Label = $Backdrop/Card/VBox/Stats/CubesRow/Value
@onready var boss_row: HBoxContainer = $Backdrop/Card/VBox/Stats/BossRow
@onready var boss_value: Label = $Backdrop/Card/VBox/Stats/BossRow/Value
@onready var time_value: Label = $Backdrop/Card/VBox/Stats/TimeRow/Value
@onready var best_row: HBoxContainer = $Backdrop/Card/VBox/Stats/BestRow
@onready var best_value: Label = $Backdrop/Card/VBox/Stats/BestRow/Value
@onready var record_badge: Label = $Backdrop/Card/VBox/RecordBadge
@onready var prompt_label: Label = $Backdrop/Card/VBox/PromptLabel


func setup(stage_name: String, boss_name: String, elapsed_sec: float, target_scene: String, stage_key: String = "") -> void:
	_target_scene = target_scene
	subtitle_label.text = stage_name
	stars_value.text = "%d" % GameState.stars_collected
	cubes_value.text = "%d / %d" % [GameState.cubes_collected, GameState.cubes_required]
	if boss_name.is_empty():
		boss_row.visible = false
	else:
		boss_row.visible = true
		boss_value.text = boss_name
	var total_s := maxi(0, int(elapsed_sec))
	time_value.text = "%02d:%02d" % [total_s / 60, total_s % 60]
	if stage_key.is_empty():
		best_row.visible = false
		record_badge.visible = false
	else:
		var rec := GameState.record_stage_clear(stage_key, GameState.stars_collected, elapsed_sec)
		var bt := maxi(0, int(rec.get("best_time", elapsed_sec)))
		best_row.visible = true
		best_value.text = "%02d:%02d  (%d★)" % [bt / 60, bt % 60, int(rec.get("best_stars", GameState.stars_collected))]
		var badges: Array[String] = []
		if bool(rec.get("new_best_time", false)) or bool(rec.get("new_best_stars", false)):
			badges.append("★ NEW RECORD! ★")
		if bool(rec.get("no_damage", false)):
			badges.append("★ NO-DAMAGE BONUS! ★")
		record_badge.visible = not badges.is_empty()
		record_badge.text = "  ".join(badges)


func _process(delta: float) -> void:
	_time += delta
	if _grace_timer > 0.0:
		_grace_timer = maxf(0.0, _grace_timer - delta)
	prompt_label.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 5.2))


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _grace_timer > 0.0:
		return
	var triggered := false
	if event is InputEventKey and event.pressed and not event.echo:
		triggered = true
	elif event is InputEventJoypadButton and event.pressed:
		triggered = true
	elif event is InputEventMouseButton and event.pressed:
		triggered = true
	if triggered:
		_leaving = true
		get_viewport().set_input_as_handled()
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("play_ui_sfx"):
			audio_mgr.play_ui_sfx("ui_confirm")
		SceneTransition.transition_to(_target_scene)
