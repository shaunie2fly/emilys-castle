extends Node

const SETTINGS_PATH := "user://audio_settings.cfg"
const SOUND_TEST_SCENE := "res://scenes/ui/sound_test_overlay.tscn"

const SFX_VOICE_COUNT := 16
const UI_VOICE_COUNT := 4
const STAR_PENTATONIC_SEMITONES := [0, 2, 4, 7, 9, 12, 14]
const STAR_COMBO_WINDOW := 1.2

const MUSIC_IDS: Array[String] = [
	"title_theme",
	"whispering_woods",
	"sky_islands",
	"castle_hall",
	"winter_wonderland",
	"boss_grinch",
	"boss_rainbow_king",
	"jingle_discovery",
	"jingle_victory",
	"jingle_defeat",
]

const SFX_GROUPS := {
	"Player": [
		"step_1", "step_2", "step_3",
		"crawl_step_1", "crawl_step_2", "belly_slide",
		"jump", "land", "skid",
		"broom_mount", "broom_dismount", "broom_hover_loop",
		"emily_hurt", "golden_shield_pop",
		"starlight_dash", "wall_jump", "low_slide", "flutter_hover", "double_jump",
		"ice_skid",
	],
	"Combat": [
		"wand_tap", "wand_charge_loop", "wand_charge_ready", "wand_comet_release",
		"bolt_impact", "sparkle_counter", "guard_block", "guard_break",
		"monster_telegraph", "monster_hit", "monster_poof",
	],
	"Enemies": [
		"honey_shoot", "honey_stick", "bee_pollen_shoot", "squadron_clear",
		"water_leap", "water_splash_in", "stinky_sleep", "rose_shot",
		"snowball_throw", "ornament_pop",
		"penguin_slide", "seal_bark", "grinch_laugh", "grinch_defeat",
	],
	"World": [
		"bush_rustle", "fruit_heal",
		"star_touch", "star_hud_land",
		"cube_crack_1", "cube_crack_2", "cube_overcharge", "cube_shatter",
		"cube_star_release", "cube_star_fly", "cube_star_dock", "cube_all_unlocked",
		"chest_open", "gate_open",
		"platform_activate", "platform_arrive",
		"gift_bounce", "xmas_chime", "icicle_crack",
	],
	"Items": [
		"powerup_pickup", "bubble_bounce", "powerup_expiring",
	],
	"UI": [
		"dialogue_blip_tree", "dialogue_advance",
		"ui_hover", "ui_confirm", "ui_pause",
	],
}

var _music_streams: Dictionary = {}
var _music_status: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _missing_music_logged: Dictionary = {}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _jingle_player: AudioStreamPlayer
var _active_music_deck: int = 0
var _current_music_id: String = ""
var _music_base_db: float = -4.0
var _music_ducked: bool = false
var _music_duck_db: float = -5.0
var _music_tween: Tween

var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _ui_cursor: int = 0
var _loop_players: Dictionary = {}
var _loop_tweens: Dictionary = {}

var _bus_linear_volumes: Dictionary = {
	"Master": 1.0,
	"Music": 0.85,
	"SFX": 0.90,
	"UI": 0.90,
}

var _star_combo_index: int = 0
var _star_combo_timer: float = 0.0
var _sound_test_overlay: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	reload_streams()
	load_settings()


func _process(delta: float) -> void:
	if _star_combo_timer > 0.0:
		_star_combo_timer = maxf(0.0, _star_combo_timer - delta)
		if _star_combo_timer <= 0.0:
			_star_combo_index = 0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		toggle_sound_test()
		get_viewport().set_input_as_handled()


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.name = "MusicDeckA"
	_music_a.bus = _safe_bus(&"Music")
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicDeckB"
	_music_b.bus = _safe_bus(&"Music")
	add_child(_music_b)

	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.name = "JinglePlayer"
	_jingle_player.bus = _safe_bus(&"Music")
	_jingle_player.finished.connect(_on_jingle_finished)
	add_child(_jingle_player)

	for i in SFX_VOICE_COUNT:
		var p := AudioStreamPlayer.new()
		p.name = "SFXVoice%d" % i
		p.bus = _safe_bus(&"SFX")
		add_child(p)
		_sfx_pool.append(p)

	for i in UI_VOICE_COUNT:
		var p := AudioStreamPlayer.new()
		p.name = "UIVoice%d" % i
		p.bus = _safe_bus(&"UI")
		add_child(p)
		_ui_pool.append(p)


func _safe_bus(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else &"Master"


func reload_streams() -> void:
	_music_streams.clear()
	_music_status.clear()
	_sfx_streams.clear()

	for track_id in MUSIC_IDS:
		var base := "res://audio/music/" + track_id
		var loaded := _try_load_audio(base, [".ogg", ".wav"])
		if loaded["stream"] != null:
			_music_streams[track_id] = loaded["stream"]
			_music_status[track_id] = "LOADED " + loaded["ext"]
		else:
			_music_status[track_id] = "AWAITING FILE"

	for group_name in SFX_GROUPS.keys():
		var folder := String(group_name).to_lower()
		for sfx_id in SFX_GROUPS[group_name]:
			var base := "res://audio/sfx/%s/%s" % [folder, sfx_id]
			var loaded := _try_load_audio(base, [".wav", ".ogg"])
			if loaded["stream"] != null:
				_sfx_streams[sfx_id] = loaded["stream"]


func _try_load_audio(base_path: String, exts: Array) -> Dictionary:
	for raw_ext in exts:
		var ext := String(raw_ext)
		var full := base_path + ext
		if ResourceLoader.exists(full):
			var res := load(full)
			if res is AudioStream:
				return {"stream": res, "ext": ext}
		elif ext == ".ogg" and FileAccess.file_exists(full):
			var ogg := AudioStreamOggVorbis.load_from_file(full)
			if ogg != null:
				return {"stream": ogg, "ext": ext}
		elif ext == ".wav" and FileAccess.file_exists(full):
			var wav := AudioStreamWAV.load_from_file(full)
			if wav != null:
				return {"stream": wav, "ext": ext}
	return {"stream": null, "ext": ""}


func get_music_status(track_id: String) -> String:
	return _music_status.get(track_id, "AWAITING FILE")


func get_sfx_stream(sfx_id: String) -> AudioStream:
	return _sfx_streams.get(sfx_id, null)


func _prepare_loop_stream(src: AudioStream, enable_loop: bool) -> AudioStream:
	var stream := src.duplicate()
	if stream is AudioStreamOggVorbis:
		stream.loop = enable_loop
	elif stream is AudioStreamWAV:
		if enable_loop:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(round(stream.get_length() * float(stream.mix_rate)))
		else:
			stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func _get_active_music_player() -> AudioStreamPlayer:
	return _music_a if _active_music_deck == 0 else _music_b


func play_music(track_id: String, fade_duration: float = 0.8, volume_db: float = -4.0) -> void:
	if _current_music_id == track_id and _get_active_music_player().playing:
		return
	var src: AudioStream = _music_streams.get(track_id, null)
	if src == null:
		if not _missing_music_logged.has(track_id):
			_missing_music_logged[track_id] = true
			print("[AudioManager] Music '%s' awaiting drop-in file in res://audio/music/" % track_id)
		return

	var old_player := _get_active_music_player()
	_active_music_deck = 1 - _active_music_deck
	var new_player := _get_active_music_player()
	_current_music_id = track_id
	_music_base_db = volume_db
	var target_db := _effective_music_db()

	new_player.stream = _prepare_loop_stream(src, true)
	new_player.volume_db = -42.0 if fade_duration > 0.0 else target_db
	new_player.play()

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if fade_duration > 0.0:
		_music_tween = create_tween()
		_music_tween.set_parallel(true)
		_music_tween.tween_property(new_player, "volume_db", target_db, fade_duration)
		if old_player.playing:
			_music_tween.tween_property(old_player, "volume_db", -45.0, fade_duration)
			_music_tween.chain().tween_callback(old_player.stop)
	elif old_player.playing:
		old_player.stop()


func stop_music(fade_duration: float = 0.5) -> void:
	_current_music_id = ""
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	var active := _get_active_music_player()
	if fade_duration > 0.0 and active.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(active, "volume_db", -45.0, fade_duration)
		_music_tween.tween_callback(func() -> void:
			_music_a.stop()
			_music_b.stop()
		)
	else:
		_music_a.stop()
		_music_b.stop()


func _effective_music_db() -> float:
	return _music_base_db + (_music_duck_db if _music_ducked else 0.0)


func set_music_ducked(ducked: bool, duck_db: float = -5.0) -> void:
	if ducked == _music_ducked and (not ducked or is_equal_approx(_music_duck_db, duck_db)):
		return
	_music_ducked = ducked
	if ducked:
		_music_duck_db = duck_db
	var active := _get_active_music_player()
	if not active.playing:
		return
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(active, "volume_db", _effective_music_db(), 0.22)


func play_jingle(jingle_id: String, volume_db: float = -2.0, duck_db: float = -5.0) -> void:
	var src: AudioStream = _music_streams.get(jingle_id, null)
	if src == null:
		return
	set_music_ducked(true, duck_db)
	_jingle_player.stream = _prepare_loop_stream(src, false)
	_jingle_player.volume_db = volume_db
	_jingle_player.play()


func _on_jingle_finished() -> void:
	set_music_ducked(false)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.0, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if GameState.is_demo_mode:
		return
	var stream: AudioStream = _sfx_streams.get(sfx_id, null)
	if stream == null:
		return
	var p := _acquire_pool_player(_sfx_pool, true)
	p.stream = stream
	p.volume_db = volume_db
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	p.pitch_scale = maxf(0.25, pitch_scale + jitter)
	p.play()


func play_random_sfx(sfx_ids: Array, pitch_jitter: float = 0.08, volume_db: float = 0.0) -> void:
	if GameState.is_demo_mode or sfx_ids.is_empty():
		return
	var chosen := String(sfx_ids[randi() % sfx_ids.size()])
	play_sfx(chosen, pitch_jitter, volume_db, 1.0)


func play_ui(sfx_id: String, pitch_jitter: float = 0.0, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _sfx_streams.get(sfx_id, null)
	if stream == null:
		return
	var p := _acquire_pool_player(_ui_pool, false)
	p.stream = stream
	p.volume_db = volume_db
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	p.pitch_scale = maxf(0.5, 1.0 + jitter)
	p.play()


func play_star_hud_land() -> void:
	if GameState.is_demo_mode:
		return
	var semitones: int = STAR_PENTATONIC_SEMITONES[mini(_star_combo_index, STAR_PENTATONIC_SEMITONES.size() - 1)]
	var pitch := pow(2.0, float(semitones) / 12.0)
	play_sfx("star_hud_land", 0.0, 0.0, pitch)
	_star_combo_index = mini(_star_combo_index + 1, STAR_PENTATONIC_SEMITONES.size() - 1)
	_star_combo_timer = STAR_COMBO_WINDOW


func play_star_pickup() -> void:
	play_star_hud_land()


func _acquire_pool_player(pool: Array[AudioStreamPlayer], is_sfx: bool) -> AudioStreamPlayer:
	for p in pool:
		if not p.playing:
			return p
	if is_sfx:
		var p := pool[_sfx_cursor % pool.size()]
		_sfx_cursor += 1
		return p
	var up := pool[_ui_cursor % pool.size()]
	_ui_cursor += 1
	return up


func is_loop_playing(loop_id: String) -> bool:
	var p: AudioStreamPlayer = _loop_players.get(loop_id, null)
	return p != null and is_instance_valid(p) and p.playing


func start_loop(loop_id: String, volume_db: float = -10.0) -> void:
	if GameState.is_demo_mode:
		return
	var src: AudioStream = _sfx_streams.get(loop_id, null)
	if src == null:
		return
	if _loop_tweens.has(loop_id):
		var old_tw: Tween = _loop_tweens[loop_id]
		if old_tw and old_tw.is_valid():
			old_tw.kill()
		_loop_tweens.erase(loop_id)

	var p: AudioStreamPlayer = _loop_players.get(loop_id, null)
	if p == null or not is_instance_valid(p):
		p = AudioStreamPlayer.new()
		p.name = "Loop_" + loop_id
		p.bus = _safe_bus(&"SFX")
		add_child(p)
		_loop_players[loop_id] = p

	p.volume_db = volume_db
	if not p.playing:
		p.stream = _prepare_loop_stream(src, true)
		p.pitch_scale = 1.0
		p.play()


func set_loop_pitch(loop_id: String, pitch: float) -> void:
	var p: AudioStreamPlayer = _loop_players.get(loop_id, null)
	if p != null and is_instance_valid(p) and p.playing:
		p.pitch_scale = maxf(0.25, pitch)


func stop_loop(loop_id: String, fade_out: float = 0.12) -> void:
	var p: AudioStreamPlayer = _loop_players.get(loop_id, null)
	if p == null or not is_instance_valid(p) or not p.playing:
		return
	if _loop_tweens.has(loop_id):
		var old_tw: Tween = _loop_tweens[loop_id]
		if old_tw and old_tw.is_valid():
			old_tw.kill()
		_loop_tweens.erase(loop_id)

	if fade_out > 0.0:
		var tw := create_tween()
		_loop_tweens[loop_id] = tw
		tw.tween_property(p, "volume_db", -45.0, fade_out)
		tw.tween_callback(func() -> void:
			if is_instance_valid(p):
				p.stop()
		)
	else:
		p.stop()


func stop_all_loops() -> void:
	for loop_id in _loop_players.keys():
		stop_loop(String(loop_id), 0.0)


func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var clamped := clampf(linear_value, 0.0, 1.0)
	_bus_linear_volumes[bus_name] = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func get_bus_volume(bus_name: String) -> float:
	if _bus_linear_volumes.has(bus_name):
		return float(_bus_linear_volumes[bus_name])
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus_name in ["Master", "Music", "SFX", "UI"]:
		cfg.set_value("volumes", bus_name, get_bus_volume(bus_name))
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	for bus_name in ["Master", "Music", "SFX", "UI"]:
		var default_val := float(_bus_linear_volumes.get(bus_name, 1.0))
		var val := float(cfg.get_value("volumes", bus_name, default_val)) if err == OK else default_val
		set_bus_volume(bus_name, val)


func toggle_sound_test() -> void:
	if _sound_test_overlay == null or not is_instance_valid(_sound_test_overlay):
		if ResourceLoader.exists(SOUND_TEST_SCENE):
			var packed: PackedScene = load(SOUND_TEST_SCENE)
			_sound_test_overlay = packed.instantiate()
			add_child(_sound_test_overlay)
	if _sound_test_overlay != null and _sound_test_overlay.has_method("toggle_visibility"):
		_sound_test_overlay.toggle_visibility()
