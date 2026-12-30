extends CanvasLayer

const HUD_TEX := "res://art/ui/Hearts_HUD_UI_Spritesheet.png"
const STAR_SHEET_TEX := "res://art/items/Collectible_Golden_Star_Spritesheet.png"
const MAGIC_CUBE_TEX := "res://art/items/Magic_Cube_Revised_Spritesheet.png"
const POWERUPS_TEX := "res://art/items/Emily_Powerups_Spritesheet.png"
const POWERUP_BAR_COLORS := {
	0: Color(0.976, 0.78, 0.31, 1.0),
	1: Color(1.0, 0.435, 0.847, 1.0),
	2: Color(0.369, 0.902, 1.0, 1.0),
	3: Color(1.0, 0.718, 0.012, 1.0),
}
const FLYING_STAR_SCENE := preload("res://scenes/ui/flying_hud_star.tscn")
const CUBE_SLOT_EMPTY_COLOR := Color(0.35, 0.38, 0.48, 0.55)
const CUBE_SLOT_LIT_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const STAGE_1_SCENE := "res://scenes/levels/stage_1_woods.tscn"
const STAGE_2_SCENE := "res://scenes/levels/stage_2_sky_islands.tscn"
const CHRISTMAS_SCENE := "res://scenes/levels/stage_christmas.tscn"
const CASTLE_PREVIEW_SCENE := "res://scenes/levels/castle_interior_preview.tscn"
const TITLE_SCREEN_SCENE := "res://scenes/ui/title_screen.tscn"

const RECT_HEART_FULL := Rect2(51, 76, 180, 155)
const RECT_HEART_HALF := Rect2(300, 76, 180, 155)
const RECT_HEART_EMPTY := Rect2(544, 76, 180, 155)
const RECT_HEART_GOLD := Rect2(794, 76, 180, 155)
const RECT_PORTRAIT := Rect2(51, 288, 186, 186)
const RECT_SLOT_BROWN := Rect2(256, 300, 154, 155)
const RECT_SLOT_GOLD := Rect2(422, 288, 174, 179)
const RECT_WAND := Rect2(614, 326, 103, 110)
const RECT_BROOM := Rect2(736, 320, 109, 128)
const RECT_CUBE := Rect2(870, 320, 103, 122)
const RECT_BAR_BG := Rect2(51, 518, 922, 97)
const RECT_BAR_FILL := Rect2(51, 633, 922, 97)
const RECT_ARROW := Rect2(793, 800, 71, 52)
const RECT_STAR := Rect2(787, 883, 84, 90)

var _tex_full: AtlasTexture
var _tex_half: AtlasTexture
var _tex_empty: AtlasTexture
var _tex_gold: AtlasTexture
var _tex_slot_brown: AtlasTexture
var _tex_slot_gold: AtlasTexture
var _toast_tween: Tween
var _star_punch_tween: Tween
var _banner_tween: Tween
var _golden_pop_tween: Tween
var _had_golden_heart: bool = false
var _last_hp: int = 6
var _damage_flash_tween: Tween
var _combo_punch_tween: Tween
var _combo_time_left: float = 0.0
var _combo_max_time: float = 3.5

var displayed_stars: int = 0
var displayed_cubes: int = 0
var _pending_cube_flights: int = 0
var _cube_slots: Array[TextureRect] = []
var _tex_cube_slot: AtlasTexture
var _tex_powerups: Dictionary = {}
var _tex_springy_boots: AtlasTexture
var _powerup_badges: Dictionary = {}
var _slot_shimmer_time: float = 0.0
var _lines: Array = []
var _index: int = 0
var _just_opened: bool = false
var _bob_time: float = 0.0
var _arrow_base_y: float = 51.0
var _type_progress: float = 0.0
var _last_blip_chars: int = 0
var _speaker_is_tree: bool = false

@onready var portrait_rect: TextureRect = $TopLeft/PortraitFrame
@onready var heart_nodes: Array[TextureRect] = [
	$TopLeft/BarsColumn/HeartsRow/Heart1,
	$TopLeft/BarsColumn/HeartsRow/Heart2,
	$TopLeft/BarsColumn/HeartsRow/Heart3,
]
@onready var bonus_heart: TextureRect = $TopLeft/BarsColumn/HeartsRow/BonusHeart
@onready var bonus_heart_sparkles: CPUParticles2D = $TopLeft/BarsColumn/HeartsRow/BonusHeart/BonusHeartSparkles
@onready var bonus_glint_a: Polygon2D = $TopLeft/BarsColumn/HeartsRow/BonusHeart/GlintA
@onready var bonus_glint_b: Polygon2D = $TopLeft/BarsColumn/HeartsRow/BonusHeart/GlintB
@onready var magic_bar: TextureProgressBar = $TopLeft/BarsColumn/MagicBar
@onready var star_icon: TextureRect = $TopRight/StarCounter/StarIcon
@onready var star_label: Label = $TopRight/StarCounter/StarLabel
@onready var cube_slots_container: HBoxContainer = $TopRight/CubeSlots
@onready var boots_badge: TextureRect = $TopRight/BootsBadge
@onready var active_powerups_box: HBoxContainer = $ActivePowerups
@onready var damage_flash: ColorRect = $DamageFlash
@onready var combo_label: Label = $ComboLabel
@onready var combo_bar_bg: ColorRect = $ComboBarBg
@onready var combo_bar_fill: ColorRect = $ComboBarBg/ComboBarFill
@onready var wand_slot: TextureRect = $TopRight/WandSlot
@onready var wand_icon: TextureRect = $TopRight/WandSlot/WandIcon
@onready var broom_slot: TextureRect = $TopRight/BroomSlot
@onready var broom_icon: TextureRect = $TopRight/BroomSlot/BroomIcon
@onready var toast_label: Label = $ToastLabel
@onready var unlock_banner: PanelContainer = $UnlockBanner
@onready var unlock_banner_label: Label = $UnlockBanner/BannerLabel

@onready var dialogue_panel: Control = $DialoguePanel
@onready var speaker_label: Label = $DialoguePanel/SpeakerLabel
@onready var body_label: Label = $DialoguePanel/BodyLabel
@onready var continue_arrow: TextureRect = $DialoguePanel/ContinueArrow

@onready var pause_overlay: Control = $PauseOverlay
@onready var btn_resume: Button = $PauseOverlay/CenterBox/VBox/ResumeBtn
@onready var btn_restart: Button = $PauseOverlay/CenterBox/VBox/RestartBtn
@onready var btn_stage1: Button = $PauseOverlay/CenterBox/VBox/Stage1Btn
@onready var btn_stage2: Button = $PauseOverlay/CenterBox/VBox/Stage2Btn
@onready var btn_castle: Button = $PauseOverlay/CenterBox/VBox/CastleBtn
@onready var btn_christmas: Button = $PauseOverlay/CenterBox/VBox/ChristmasBtn
@onready var btn_title: Button = $PauseOverlay/CenterBox/VBox/TitleBtn
@onready var btn_rumble: Button = $PauseOverlay/CenterBox/VBox/RumbleBtn
@onready var slider_master: HSlider = $PauseOverlay/CenterBox/VBox/AudioSliders/MasterRow/MasterSlider
@onready var slider_music: HSlider = $PauseOverlay/CenterBox/VBox/AudioSliders/MusicRow/MusicSlider
@onready var slider_sfx: HSlider = $PauseOverlay/CenterBox/VBox/AudioSliders/SfxRow/SfxSlider


func _ready() -> void:
	_tex_full = SpriteHelper.make_atlas(HUD_TEX, RECT_HEART_FULL)
	_tex_half = SpriteHelper.make_atlas(HUD_TEX, RECT_HEART_HALF)
	_tex_empty = SpriteHelper.make_atlas(HUD_TEX, RECT_HEART_EMPTY)
	_tex_gold = SpriteHelper.make_atlas(HUD_TEX, RECT_HEART_GOLD)
	_tex_slot_brown = SpriteHelper.make_atlas(HUD_TEX, RECT_SLOT_BROWN)
	_tex_slot_gold = SpriteHelper.make_atlas(HUD_TEX, RECT_SLOT_GOLD)

	portrait_rect.texture = SpriteHelper.make_atlas(HUD_TEX, RECT_PORTRAIT)
	bonus_heart.texture = _tex_gold
	magic_bar.texture_under = SpriteHelper.make_atlas(HUD_TEX, RECT_BAR_BG)
	magic_bar.texture_progress = SpriteHelper.make_atlas(HUD_TEX, RECT_BAR_FILL)
	star_icon.texture = SpriteHelper.make_atlas(STAR_SHEET_TEX, Rect2(0, 0, 256, 256))
	_tex_cube_slot = SpriteHelper.make_atlas(MAGIC_CUBE_TEX, Rect2(0, 0, 256, 256))
	for i in 4:
		_tex_powerups[i] = SpriteHelper.make_atlas(POWERUPS_TEX, Rect2(float(i) * 512.0, 0.0, 512.0, 512.0))
	_tex_springy_boots = SpriteHelper.make_atlas(POWERUPS_TEX, Rect2(0.0, 512.0, 512.0, 512.0))
	boots_badge.texture = _tex_springy_boots
	wand_icon.texture = SpriteHelper.make_atlas(HUD_TEX, RECT_WAND)
	broom_icon.texture = SpriteHelper.make_atlas(HUD_TEX, RECT_BROOM)
	continue_arrow.texture = SpriteHelper.make_atlas(HUD_TEX, RECT_ARROW)
	_arrow_base_y = continue_arrow.position.y

	GameState.health_changed.connect(update_health)
	GameState.magic_changed.connect(update_magic)
	GameState.cubes_changed.connect(update_cubes)
	GameState.cube_freed_at_screen_pos.connect(_on_cube_freed_at_screen_pos)
	GameState.stars_changed.connect(update_stars)
	GameState.star_collected_at_screen_pos.connect(_on_star_collected_at_screen_pos)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.dialogue_requested.connect(open_dialogue)
	GameState.powerup_started.connect(_on_powerup_changed)
	GameState.powerup_refreshed.connect(_on_powerup_changed)
	GameState.powerup_hit_absorbed.connect(_on_powerup_changed)
	GameState.powerup_ended.connect(_on_powerup_ended)
	GameState.combo_changed.connect(_on_combo_changed)

	btn_resume.pressed.connect(_on_resume_pressed)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_stage1.pressed.connect(_on_jump_stage_1)
	btn_stage2.pressed.connect(_on_jump_stage_2)
	btn_castle.pressed.connect(_on_jump_castle)
	btn_christmas.pressed.connect(_on_jump_christmas)
	btn_title.pressed.connect(_on_return_to_title)
	btn_rumble.pressed.connect(_on_rumble_toggled)
	_update_rumble_btn_text()
	_wire_pause_navigation()

	_init_audio_sliders()

	_had_golden_heart = GameState.has_golden_heart
	_last_hp = GameState.health
	update_health(GameState.health, GameState.max_health, GameState.has_golden_heart)
	update_magic(GameState.magic, GameState.max_magic)
	_rebuild_cube_slots(GameState.cubes_required)
	displayed_cubes = GameState.cubes_collected
	_refresh_cube_slot_states()
	update_stars(GameState.stars_collected)
	_on_inventory_changed()
	_rebuild_powerup_badges()
	update_broom(false)
	toast_label.visible = false
	unlock_banner.visible = false
	dialogue_panel.visible = false
	pause_overlay.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not get_tree().paused:
		_slot_shimmer_time += delta
		for i in _cube_slots.size():
			var slot := _cube_slots[i]
			if i < displayed_cubes:
				var glow := 1.0 + 0.14 * (0.5 + 0.5 * sin(_slot_shimmer_time * 4.2 + float(i) * 1.1))
				slot.self_modulate = Color(glow, glow * 0.96, 0.88, 1.0)
			else:
				slot.self_modulate = Color.WHITE
		if bonus_heart.visible:
			var g := 1.0 + 0.16 * (0.5 + 0.5 * sin(_slot_shimmer_time * 5.2))
			bonus_heart.self_modulate = Color(g, g * 0.96, 0.84 + 0.12 * (g - 1.0), 1.0)
			var tw_a := pow(0.5 + 0.5 * sin(_slot_shimmer_time * 5.8), 2.2)
			var tw_b := pow(0.5 + 0.5 * sin(_slot_shimmer_time * 5.8 + 2.4), 2.2)
			bonus_glint_a.scale = Vector2.ONE * (0.35 + 0.95 * tw_a)
			bonus_glint_a.color.a = 0.2 + 0.8 * tw_a
			bonus_glint_a.rotation = _slot_shimmer_time * 1.2
			bonus_glint_b.scale = Vector2.ONE * (0.3 + 0.85 * tw_b)
			bonus_glint_b.color.a = 0.2 + 0.8 * tw_b
			bonus_glint_b.rotation = -_slot_shimmer_time * 1.0
		if combo_bar_bg.visible:
			_combo_time_left = maxf(0.0, _combo_time_left - delta)
			combo_bar_fill.size.x = 78.0 * clampf(_combo_time_left / maxf(0.01, _combo_max_time), 0.0, 1.0)
			if _combo_time_left <= 0.8:
				combo_bar_fill.modulate.a = 0.4 + 0.6 * (0.5 + 0.5 * sin(_slot_shimmer_time * 22.0))
			else:
				combo_bar_fill.modulate.a = 1.0
		if GameState.health == 1 and not GameState.has_golden_heart:
			var lp := 0.5 + 0.5 * sin(_slot_shimmer_time * 9.5)
			heart_nodes[0].pivot_offset = heart_nodes[0].size * 0.5
			heart_nodes[0].scale = Vector2.ONE * (1.0 + 0.13 * lp)
			heart_nodes[0].self_modulate = Color(1.0 + 0.45 * lp, 1.0 - 0.16 * lp, 1.0 - 0.16 * lp, 1.0)
		else:
			heart_nodes[0].scale = Vector2.ONE
			heart_nodes[0].self_modulate = Color.WHITE
		_update_powerup_badges()
	if get_tree().paused or not dialogue_panel.visible:
		return
	_bob_time += delta
	continue_arrow.position.y = _arrow_base_y + sin(_bob_time * 6.0) * 1.5
	if body_label.visible_characters >= 0 and body_label.visible_characters < body_label.text.length():
		_type_progress += delta * 48.0
		var next_chars := mini(body_label.text.length(), int(_type_progress))
		if next_chars > body_label.visible_characters:
			body_label.visible_characters = next_chars
			if next_chars - _last_blip_chars >= 3:
				_last_blip_chars = next_chars
				if _speaker_is_tree:
					_play_ui_sfx("dialogue_blip_tree", 0.06, -2.0)
				else:
					_play_ui_sfx("ui_hover", 0.05, -4.0)
	if _just_opened:
		_just_opened = false
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept"):
		advance_dialogue()


func toggle_pause() -> void:
	var next_paused := not get_tree().paused
	get_tree().paused = next_paused
	pause_overlay.visible = next_paused
	_play_ui_sfx("ui_pause")
	if next_paused:
		_update_rumble_btn_text()
		btn_resume.call_deferred("grab_focus")
	else:
		var audio_mgr := get_node_or_null("/root/AudioManager")
		if audio_mgr != null and audio_mgr.has_method("save_settings"):
			audio_mgr.save_settings()


func _wire_pause_navigation() -> void:
	var controls: Array[Control] = [
		btn_resume, btn_restart, btn_stage1, btn_stage2, btn_castle, btn_christmas,
		btn_title, btn_rumble, slider_master, slider_music, slider_sfx,
	]
	var count := controls.size()
	for i in count:
		var ctrl := controls[i]
		var prev_ctrl := controls[(i - 1 + count) % count]
		var next_ctrl := controls[(i + 1) % count]
		ctrl.focus_mode = Control.FOCUS_ALL
		ctrl.focus_neighbor_top = ctrl.get_path_to(prev_ctrl)
		ctrl.focus_neighbor_bottom = ctrl.get_path_to(next_ctrl)
		ctrl.mouse_entered.connect(_play_ui_hover)
		ctrl.focus_entered.connect(_play_ui_hover)


func _update_rumble_btn_text() -> void:
	btn_rumble.text = "Controller Rumble: %s" % ("ON" if GameState.rumble_enabled else "OFF")


func _on_rumble_toggled() -> void:
	var next_enabled := not GameState.rumble_enabled
	GameState.set_rumble_enabled(next_enabled)
	_update_rumble_btn_text()
	_play_ui_sfx("ui_confirm")
	if next_enabled:
		GameState.rumble(0.4, 0.6, 0.10)


func _init_audio_sliders() -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("get_bus_volume"):
		slider_master.set_value_no_signal(audio_mgr.get_bus_volume("Master"))
		slider_music.set_value_no_signal(audio_mgr.get_bus_volume("Music"))
		slider_sfx.set_value_no_signal(audio_mgr.get_bus_volume("SFX"))
	slider_master.value_changed.connect(func(v: float) -> void: _on_bus_slider_changed("Master", v))
	slider_music.value_changed.connect(func(v: float) -> void: _on_bus_slider_changed("Music", v))
	slider_sfx.value_changed.connect(func(v: float) -> void: _on_bus_slider_changed("SFX", v))
	slider_master.drag_ended.connect(func(_changed: bool) -> void: _on_bus_slider_saved(false))
	slider_music.drag_ended.connect(func(_changed: bool) -> void: _on_bus_slider_saved(false))
	slider_sfx.drag_ended.connect(func(_changed: bool) -> void: _on_bus_slider_saved(true))


func _on_bus_slider_changed(bus_name: String, linear_val: float) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("set_bus_volume"):
		audio_mgr.set_bus_volume(bus_name, linear_val)


func _on_bus_slider_saved(play_preview: bool) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("save_settings"):
		audio_mgr.save_settings()
	if play_preview:
		_play_ui_sfx("ui_confirm")


func _play_ui_hover() -> void:
	if pause_overlay.visible:
		_play_ui_sfx("ui_hover")


func _play_ui_sfx(sfx_id: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("play_ui"):
		audio_mgr.play_ui(sfx_id, pitch_jitter, volume_db)


func _on_resume_pressed() -> void:
	_play_ui_sfx("ui_confirm")
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("save_settings"):
		audio_mgr.save_settings()
	get_tree().paused = false
	pause_overlay.visible = false


func _on_restart_pressed() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	var cur := get_tree().current_scene.scene_file_path if get_tree().current_scene else STAGE_1_SCENE
	SceneTransition.transition_to(cur)


func _on_jump_stage_1() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	SceneTransition.transition_to(STAGE_1_SCENE)


func _on_jump_stage_2() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	SceneTransition.transition_to(STAGE_2_SCENE)


func _on_jump_castle() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	SceneTransition.transition_to(CASTLE_PREVIEW_SCENE)


func _on_jump_christmas() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	SceneTransition.transition_to(CHRISTMAS_SCENE)


func _on_return_to_title() -> void:
	_play_ui_sfx("ui_confirm")
	pause_overlay.visible = false
	get_tree().paused = false
	SceneTransition.transition_to(TITLE_SCREEN_SCENE)


func show_stage_banner(title_text: String) -> void:
	_show_banner_text(title_text, 2.2)


func _show_banner_text(banner_text: String, hold_sec: float = 2.1) -> void:
	unlock_banner_label.text = banner_text
	unlock_banner.visible = true
	unlock_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(unlock_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(hold_sec)
	_banner_tween.tween_property(unlock_banner, "modulate:a", 0.0, 0.3)
	_banner_tween.tween_callback(func() -> void: unlock_banner.visible = false)


func update_health(hp: int, _max_hp: int, has_golden_heart: bool) -> void:
	for i in heart_nodes.size():
		var heart_hp := clampi(hp - i * 2, 0, 2)
		if heart_hp == 2:
			heart_nodes[i].texture = _tex_full
		elif heart_hp == 1:
			heart_nodes[i].texture = _tex_half
		else:
			heart_nodes[i].texture = _tex_empty
	bonus_heart.visible = has_golden_heart
	bonus_heart_sparkles.emitting = has_golden_heart
	if has_golden_heart and not _had_golden_heart:
		if _golden_pop_tween and _golden_pop_tween.is_valid():
			_golden_pop_tween.kill()
		bonus_heart.pivot_offset = bonus_heart.size * 0.5
		bonus_heart.scale = Vector2(1.6, 1.6)
		bonus_heart.modulate = Color(1.8, 1.65, 1.0, 1.0)
		_golden_pop_tween = create_tween()
		_golden_pop_tween.set_parallel(true)
		_golden_pop_tween.tween_property(bonus_heart, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_golden_pop_tween.tween_property(bonus_heart, "modulate", Color.WHITE, 0.30)
		bonus_heart_sparkles.restart()
	if hp < _last_hp:
		_trigger_damage_flash(Color(0.95, 0.14, 0.22, 0.26))
	elif _had_golden_heart and not has_golden_heart:
		_trigger_damage_flash(Color(1.0, 0.84, 0.28, 0.22))
	_last_hp = hp
	_had_golden_heart = has_golden_heart


func _trigger_damage_flash(flash_col: Color) -> void:
	if _damage_flash_tween and _damage_flash_tween.is_valid():
		_damage_flash_tween.kill()
	damage_flash.color = flash_col
	_damage_flash_tween = create_tween()
	_damage_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.28)


func _on_combo_changed(count: int, time_left: float, max_time: float) -> void:
	if count < 2:
		combo_label.visible = false
		combo_bar_bg.visible = false
		_combo_time_left = 0.0
		return
	combo_label.visible = true
	combo_bar_bg.visible = true
	_combo_time_left = time_left
	_combo_max_time = maxf(0.01, max_time)
	combo_label.text = "%dX COMBO!" % count
	combo_label.modulate = Color(1.0, 0.48, 0.92, 1.0) if count >= 5 else Color(1.0, 0.92, 0.36, 1.0)
	combo_bar_fill.color = combo_label.modulate
	combo_bar_fill.size.x = 78.0 * clampf(_combo_time_left / _combo_max_time, 0.0, 1.0)
	combo_bar_fill.modulate.a = 1.0
	combo_label.pivot_offset = combo_label.size * 0.5
	combo_label.scale = Vector2(1.28, 1.28)
	if _combo_punch_tween and _combo_punch_tween.is_valid():
		_combo_punch_tween.kill()
	_combo_punch_tween = create_tween()
	_combo_punch_tween.tween_property(combo_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update_magic(magic: float, max_magic: float) -> void:
	magic_bar.max_value = max_magic
	magic_bar.value = magic


func _rebuild_cube_slots(count: int) -> void:
	for child in cube_slots_container.get_children():
		child.queue_free()
	_cube_slots.clear()
	var slot_count := maxi(count, 1)
	for i in slot_count:
		var holder := Control.new()
		holder.name = "CubeSlot%d" % (i + 1)
		holder.custom_minimum_size = Vector2(20, 20)
		holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var slot := TextureRect.new()
		slot.name = "Icon"
		slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot.custom_minimum_size = Vector2(20, 20)
		slot.texture = _tex_cube_slot
		slot.position = Vector2.ZERO
		slot.size = Vector2(20, 20)
		slot.pivot_offset = Vector2(10, 10)
		holder.add_child(slot)
		cube_slots_container.add_child(holder)
		_cube_slots.append(slot)


func _refresh_cube_slot_states() -> void:
	for i in _cube_slots.size():
		var slot := _cube_slots[i]
		slot.modulate = CUBE_SLOT_LIT_COLOR if i < displayed_cubes else CUBE_SLOT_EMPTY_COLOR
		slot.scale = Vector2.ONE
		slot.position = Vector2.ZERO


func update_cubes(collected: int, required: int) -> void:
	if required != _cube_slots.size():
		_rebuild_cube_slots(required)
	if _pending_cube_flights <= 0:
		displayed_cubes = collected
		_refresh_cube_slot_states()


func _on_cube_freed_at_screen_pos(screen_pos: Vector2, slot_index: int, _total_collected: int, required: int) -> void:
	if required != _cube_slots.size():
		_rebuild_cube_slots(required)
		_refresh_cube_slot_states()
	_pending_cube_flights += 1
	var target_idx := clampi(slot_index, 0, _cube_slots.size() - 1)
	var target_slot := _cube_slots[target_idx]
	var flying_star := FLYING_STAR_SCENE.instantiate()
	add_child(flying_star)
	flying_star.launch_cube_star(screen_pos, target_slot, func() -> void: _on_cube_star_arrived(target_idx))


func _on_cube_star_arrived(slot_index: int) -> void:
	_pending_cube_flights = maxi(0, _pending_cube_flights - 1)
	displayed_cubes = mini(displayed_cubes + 1, GameState.cubes_collected)
	if slot_index >= 0 and slot_index < _cube_slots.size():
		var slot := _cube_slots[slot_index]
		slot.pivot_offset = slot.size * 0.5
		slot.scale = Vector2(1.55, 1.55)
		slot.modulate = Color(1.7, 1.55, 1.0, 1.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(slot, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(slot, "modulate", CUBE_SLOT_LIT_COLOR, 0.24)
		var shake_tw := create_tween()
		shake_tw.tween_property(slot, "position", Vector2(-1.5, 1.0), 0.035)
		shake_tw.tween_property(slot, "position", Vector2(1.5, -1.0), 0.035)
		shake_tw.tween_property(slot, "position", Vector2(-1.0, 0.5), 0.035)
		shake_tw.tween_property(slot, "position", Vector2.ZERO, 0.04)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_sfx"):
			var dock_pitch: float = [0.95, 1.0, 1.08][clampi(slot_index, 0, 2)]
			audio_mgr.play_sfx("cube_star_dock", 0.0, 0.0, dock_pitch)
		elif audio_mgr.has_method("play_star_pickup"):
			audio_mgr.play_star_pickup()
	GameState.rumble(0.45, 0.70, 0.20)

	if displayed_cubes >= GameState.cubes_required:
		_trigger_all_cubes_payoff()


func _trigger_all_cubes_payoff() -> void:
	for i in _cube_slots.size():
		var slot := _cube_slots[i]
		slot.pivot_offset = slot.size * 0.5
		var tw := create_tween()
		if i > 0:
			tw.tween_interval(float(i) * 0.06)
		tw.tween_callback(func() -> void:
			slot.scale = Vector2(1.38, 1.38)
			slot.modulate = Color(1.6, 1.45, 0.85, 1.0)
		)
		tw.tween_property(slot, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(slot, "modulate", CUBE_SLOT_LIT_COLOR, 0.24)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_sfx"):
			audio_mgr.play_sfx("cube_all_unlocked")
		if audio_mgr.has_method("play_jingle"):
			audio_mgr.play_jingle("jingle_discovery")

	var gate_text := "★ ALL STAR CUBES FREED — CASTLE GATE UNLOCKED! ★"
	_show_banner_text(gate_text, 2.1)


func update_stars(count: int) -> void:
	displayed_stars = count
	star_label.text = str(displayed_stars)


func _on_star_collected_at_screen_pos(screen_pos: Vector2, amount: int) -> void:
	var flying_star := FLYING_STAR_SCENE.instantiate()
	add_child(flying_star)
	flying_star.launch(screen_pos, star_icon, func() -> void: _on_flying_star_arrived(amount))


func _on_flying_star_arrived(amount: int) -> void:
	displayed_stars = mini(displayed_stars + amount, GameState.stars_collected)
	star_label.text = str(displayed_stars)

	star_icon.pivot_offset = star_icon.size * 0.5
	star_label.pivot_offset = star_label.size * 0.5
	if _star_punch_tween and _star_punch_tween.is_valid():
		_star_punch_tween.kill()
	star_icon.scale = Vector2(1.4, 1.4)
	star_label.scale = Vector2(1.25, 1.25)
	star_icon.modulate = Color(1.5, 1.4, 0.85, 1.0)
	_star_punch_tween = create_tween()
	_star_punch_tween.set_parallel(true)
	_star_punch_tween.tween_property(star_icon, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_star_punch_tween.tween_property(star_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_star_punch_tween.tween_property(star_icon, "modulate", Color.WHITE, 0.18)

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null:
		if audio_mgr.has_method("play_star_hud_land"):
			audio_mgr.play_star_hud_land()
		elif audio_mgr.has_method("play_star_pickup"):
			audio_mgr.play_star_pickup()
	GameState.rumble(0.45, 0.70, 0.20)


func _on_inventory_changed() -> void:
	boots_badge.visible = GameState.has_springy_boots
	broom_slot.visible = GameState.has_broom
	wand_icon.modulate = Color(1.3, 1.1, 0.7, 1.0) if GameState.has_comet_wand else Color.WHITE


func _on_powerup_changed(_type: int, _val: float = 0.0) -> void:
	_rebuild_powerup_badges(_type)


func _on_powerup_ended(_type: int) -> void:
	_rebuild_powerup_badges(-1)


func _rebuild_powerup_badges(pop_type: int = -1) -> void:
	for child in active_powerups_box.get_children():
		child.queue_free()
	_powerup_badges.clear()

	for entry in GameState.get_active_powerups():
		var ptype := int(entry["type"])
		var badge := PanelContainer.new()
		badge.name = "PowerupBadge_%d" % ptype
		badge.custom_minimum_size = Vector2(22, 24)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.08, 0.22, 0.88)
		sb.border_color = Color(0.231, 0.137, 0.212, 1.0)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 2.0
		sb.content_margin_top = 2.0
		sb.content_margin_right = 2.0
		sb.content_margin_bottom = 2.0
		badge.add_theme_stylebox_override("panel", sb)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 1)
		badge.add_child(vbox)

		var icon_holder := Control.new()
		icon_holder.custom_minimum_size = Vector2(18, 16)
		vbox.add_child(icon_holder)

		var icon := TextureRect.new()
		icon.texture = _tex_powerups.get(ptype, null)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(1, 0)
		icon.size = Vector2(16, 16)
		icon_holder.add_child(icon)

		var pips: Array[ColorRect] = []
		if ptype == GameState.TimedPowerup.BUBBLE_SHIELD:
			for pip_i in 2:
				var pip := ColorRect.new()
				pip.size = Vector2(3, 3)
				pip.position = Vector2(14, 1 + pip_i * 4)
				pip.color = Color(0.45, 0.95, 1.0, 1.0)
				icon_holder.add_child(pip)
				pips.append(pip)

		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(18, 3)
		bar_bg.color = Color(0.08, 0.04, 0.12, 0.9)
		vbox.add_child(bar_bg)

		var bar_fill := ColorRect.new()
		bar_fill.position = Vector2.ZERO
		bar_fill.size = Vector2(18, 3)
		bar_fill.color = POWERUP_BAR_COLORS.get(ptype, Color.GOLD)
		bar_bg.add_child(bar_fill)

		active_powerups_box.add_child(badge)
		_powerup_badges[ptype] = {
			"badge": badge,
			"fill": bar_fill,
			"pips": pips,
		}

		if ptype == pop_type:
			badge.pivot_offset = Vector2(11, 12)
			badge.scale = Vector2(1.35, 1.35)
			var tw := badge.create_tween()
			tw.tween_property(badge, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_update_powerup_badges()


func _update_powerup_badges() -> void:
	for entry in GameState.get_active_powerups():
		var ptype := int(entry["type"])
		var info: Dictionary = _powerup_badges.get(ptype, {})
		if info.is_empty():
			continue
		var time_left := maxf(0.0, float(entry["time_left"]))
		var max_dur := maxf(0.01, float(entry["max_duration"]))
		var ratio := clampf(time_left / max_dur, 0.0, 1.0)
		var bar_fill := info["fill"] as ColorRect
		bar_fill.size.x = 18.0 * ratio

		var badge := info["badge"] as Control
		if time_left <= 3.0:
			var speed := lerpf(18.0, 32.0, clampf(1.0 - time_left / 3.0, 0.0, 1.0))
			badge.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_slot_shimmer_time * speed))
		else:
			badge.modulate.a = 1.0

		var pips: Array = info["pips"]
		if not pips.is_empty():
			var hits_left := int(entry.get("hits_left", 0))
			for idx in pips.size():
				var pip := pips[idx] as ColorRect
				pip.color = Color(0.45, 0.95, 1.0, 1.0) if idx < hits_left else Color(0.25, 0.22, 0.32, 0.5)


func update_broom(is_flying: bool) -> void:
	wand_slot.texture = _tex_slot_brown if is_flying else _tex_slot_gold
	broom_slot.texture = _tex_slot_gold if is_flying else _tex_slot_brown
	wand_icon.modulate.a = 0.82 if is_flying else 1.0
	broom_icon.modulate.a = 1.0 if is_flying else 0.82


func _start_dialogue_line(line_text: String) -> void:
	body_label.text = line_text
	_type_progress = 0.0
	_last_blip_chars = 0
	body_label.visible_characters = 0


func open_dialogue(speaker: String, lines: Array) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	_just_opened = true
	_speaker_is_tree = (speaker == "Old Wise Tree")
	speaker_label.text = speaker
	_start_dialogue_line(str(_lines[0]))
	dialogue_panel.visible = true
	GameState.set_dialogue_active(true)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("set_music_ducked"):
		audio_mgr.set_music_ducked(true)


func advance_dialogue() -> void:
	if not dialogue_panel.visible:
		return
	if body_label.visible_characters >= 0 and body_label.visible_characters < body_label.text.length():
		body_label.visible_characters = -1
		_play_ui_sfx("dialogue_advance")
		return
	_play_ui_sfx("dialogue_advance")
	_index += 1
	if _index >= _lines.size():
		close_dialogue()
	else:
		_start_dialogue_line(str(_lines[_index]))


func close_dialogue() -> void:
	if not dialogue_panel.visible:
		return
	dialogue_panel.visible = false
	_lines = []
	body_label.visible_characters = -1
	GameState.set_dialogue_active(false)
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("set_music_ducked"):
		audio_mgr.set_music_ducked(false)


func show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	toast_label.modulate = Color.WHITE
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: toast_label.visible = false)
