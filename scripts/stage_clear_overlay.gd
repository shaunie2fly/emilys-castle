extends CanvasLayer

const INPUT_GRACE_SEC := 0.65
const PAR_TIMES := {
	"stage_1": 150.0,
	"stage_2": 180.0,
	"stage_christmas": 210.0,
}

var _target_scene: String = "res://scenes/ui/title_screen.tscn"
var _grace_timer: float = INPUT_GRACE_SEC
var _time: float = 0.0
var _leaving: bool = false
var _intro_tween: Tween
var _tally_tween: Tween
var _rank_tween: Tween
var _last_tally_tick: int = -1

@onready var backdrop: ColorRect = $Backdrop
@onready var card: PanelContainer = $Backdrop/Card
@onready var subtitle_label: Label = $Backdrop/Card/VBox/SubtitleLabel
@onready var stars_value: Label = $Backdrop/Card/VBox/Stats/StarsRow/Value
@onready var cubes_key: Label = $Backdrop/Card/VBox/Stats/CubesRow/Key
@onready var cubes_value: Label = $Backdrop/Card/VBox/Stats/CubesRow/Value
@onready var secrets_row: HBoxContainer = $Backdrop/Card/VBox/Stats/SecretsRow
@onready var secrets_value: Label = $Backdrop/Card/VBox/Stats/SecretsRow/Value
@onready var boss_row: HBoxContainer = $Backdrop/Card/VBox/Stats/BossRow
@onready var boss_value: Label = $Backdrop/Card/VBox/Stats/BossRow/Value
@onready var time_value: Label = $Backdrop/Card/VBox/Stats/TimeRow/Value
@onready var best_row: HBoxContainer = $Backdrop/Card/VBox/Stats/BestRow
@onready var best_value: Label = $Backdrop/Card/VBox/Stats/BestRow/Value
@onready var rank_value: Label = $Backdrop/Card/VBox/Stats/RankRow/Value
@onready var record_badge: Label = $Backdrop/Card/VBox/RecordBadge
@onready var prompt_label: Label = $Backdrop/Card/VBox/PromptLabel


func compute_rank(stars: int, elapsed_sec: float, damage_taken: int, found_secrets: int, total_secrets: int, stage_key: String) -> String:
	var par: float = float(PAR_TIMES.get(stage_key, 180.0))
	var all_secrets := total_secrets > 0 and found_secrets >= total_secrets
	if damage_taken == 0 or (all_secrets and elapsed_sec <= par and stars >= 15):
		return "S"
	if (damage_taken <= 2 and elapsed_sec <= par * 1.45) or all_secrets or stars >= 12:
		return "A"
	return "B"


func setup(stage_name: String, boss_name: String, elapsed_sec: float, target_scene: String, stage_key: String = "") -> void:
	_target_scene = target_scene
	subtitle_label.text = stage_name
	var target_stars := GameState.stars_collected
	stars_value.text = "%d" % target_stars
	cubes_key.text = "HOLIDAY CUBES" if stage_key == "stage_christmas" else "MAGIC CUBES"
	cubes_value.text = "%d / %d" % [GameState.cubes_collected, GameState.cubes_required]

	var found_secrets := GameState.stage_secrets_found
	var remaining_secrets := get_tree().get_nodes_in_group("secret_walls").size() if is_inside_tree() else 0
	var total_secrets := found_secrets + remaining_secrets
	if total_secrets <= 0:
		secrets_row.visible = false
	else:
		secrets_row.visible = true
		if found_secrets >= total_secrets:
			secrets_value.text = "%d / %d ★" % [found_secrets, total_secrets]
			secrets_value.add_theme_color_override("font_color", Color(1.0, 0.9, 0.36, 1.0))
		else:
			secrets_value.text = "%d / %d" % [found_secrets, total_secrets]
			secrets_value.add_theme_color_override("font_color", Color(0.74, 0.72, 0.80, 1.0))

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
		var rec := GameState.record_stage_clear(stage_key, target_stars, elapsed_sec)
		var bt := maxi(0, int(rec.get("best_time", elapsed_sec)))
		best_row.visible = true
		best_value.text = "%02d:%02d  (%d★)" % [bt / 60, bt % 60, int(rec.get("best_stars", target_stars))]
		var badges: Array[String] = []
		if bool(rec.get("new_best_time", false)) or bool(rec.get("new_best_stars", false)):
			badges.append("★ NEW RECORD! ★")
		if bool(rec.get("no_damage", false)):
			badges.append("★ NO-DAMAGE BONUS! ★")
		record_badge.visible = not badges.is_empty()
		record_badge.text = "  ".join(badges)

	var rank := compute_rank(target_stars, elapsed_sec, GameState.stage_damage_taken, found_secrets, total_secrets, stage_key)
	match rank:
		"S":
			rank_value.text = "★ S RANK ★"
			rank_value.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28, 1.0))
		"A":
			rank_value.text = "A RANK"
			rank_value.add_theme_color_override("font_color", Color(0.56, 0.96, 1.0, 1.0))
		_:
			rank_value.text = "B RANK"
			rank_value.add_theme_color_override("font_color", Color(0.92, 0.82, 1.0, 1.0))

	if is_inside_tree():
		_play_intro_animations(target_stars, rank)


func _play_intro_animations(target_stars: int, rank: String) -> void:
	_kill_tweens()
	card.pivot_offset = card.size * 0.5 if card.size != Vector2.ZERO else Vector2(168.0, 112.0)
	card.scale = Vector2(0.84, 0.84)
	card.modulate.a = 0.0
	var target_bg_alpha := backdrop.color.a
	backdrop.color.a = 0.0
	_intro_tween = create_tween()
	_intro_tween.set_parallel(true)
	_intro_tween.tween_property(backdrop, "color:a", target_bg_alpha, 0.22)
	_intro_tween.tween_property(card, "modulate:a", 1.0, 0.18)
	_intro_tween.tween_property(card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_last_tally_tick = -1
	stars_value.text = "0"
	_tally_tween = create_tween()
	_tally_tween.tween_interval(0.14)
	if target_stars > 0:
		_tally_tween.tween_method(func(val: float) -> void:
			var cur := int(round(val))
			stars_value.text = "%d" % cur
			var tick_step := maxi(1, int(ceil(float(target_stars) / 8.0)))
			var tick_bucket := cur / tick_step
			if cur > 0 and tick_bucket != _last_tally_tick:
				_last_tally_tick = tick_bucket
				var audio_mgr := get_node_or_null("/root/AudioManager")
				if audio_mgr != null and audio_mgr.has_method("play_ui"):
					audio_mgr.play_ui("ui_hover", 0.04, -8.0)
		, 0.0, float(target_stars), 0.50)
	_tally_tween.tween_callback(func() -> void:
		stars_value.text = "%d" % target_stars
		_play_rank_stamp(rank)
	)


func _play_rank_stamp(rank: String) -> void:
	if not is_inside_tree():
		return
	rank_value.pivot_offset = rank_value.size * 0.5 if rank_value.size != Vector2.ZERO else Vector2(36.0, 8.0)
	rank_value.scale = Vector2(1.5, 1.5)
	_rank_tween = create_tween()
	_rank_tween.tween_property(rank_value, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_sfx"):
		audio_mgr.play_sfx("cube_star_dock", 0.0, -2.0, 1.15 if rank == "S" else 1.0)


func _kill_tweens() -> void:
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
	if _tally_tween and _tally_tween.is_valid():
		_tally_tween.kill()
	if _rank_tween and _rank_tween.is_valid():
		_rank_tween.kill()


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
		_kill_tweens()
		get_viewport().set_input_as_handled()
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("play_ui"):
			audio_mgr.play_ui("ui_confirm")
		SceneTransition.transition_to(_target_scene)
