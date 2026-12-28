extends CanvasLayer

@onready var stop_loops_btn: Button = $Panel/RootVBox/Header/StopLoopsBtn
@onready var stop_music_btn: Button = $Panel/RootVBox/Header/StopMusicBtn
@onready var reload_btn: Button = $Panel/RootVBox/Header/ReloadBtn
@onready var close_btn: Button = $Panel/RootVBox/Header/CloseBtn
@onready var content_vbox: VBoxContainer = $Panel/RootVBox/Scroll/ContentVBox


func _ready() -> void:
	stop_loops_btn.pressed.connect(_on_stop_loops_pressed)
	stop_music_btn.pressed.connect(_on_stop_music_pressed)
	reload_btn.pressed.connect(_on_reload_pressed)
	close_btn.pressed.connect(func() -> void: visible = false)
	_rebuild_ui()


func toggle_visibility() -> void:
	visible = not visible
	if visible:
		_rebuild_ui()


func _rebuild_ui() -> void:
	for child in content_vbox.get_children():
		child.queue_free()

	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr == null:
		return

	# Music Drop-In Status Section
	var music_header := Label.new()
	music_header.text = "Music Drop-In Slots (res://audio/music/)"
	music_header.add_theme_font_size_override("font_size", 9)
	music_header.add_theme_color_override("font_color", Color(0.68, 0.9, 1.0, 1.0))
	content_vbox.add_child(music_header)

	for track_id in audio_mgr.MUSIC_IDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var name_lbl := Label.new()
		name_lbl.text = track_id
		name_lbl.custom_minimum_size = Vector2(130, 0)
		name_lbl.add_theme_font_size_override("font_size", 8)
		row.add_child(name_lbl)

		var status_text: String = audio_mgr.get_music_status(track_id)
		var status_lbl := Label.new()
		status_lbl.text = status_text
		status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		status_lbl.add_theme_font_size_override("font_size", 8)
		var is_loaded := status_text.begins_with("LOADED")
		status_lbl.add_theme_color_override("font_color", Color(0.48, 0.96, 0.56, 1.0) if is_loaded else Color(0.95, 0.72, 0.35, 0.85))
		row.add_child(status_lbl)

		var play_btn := Button.new()
		play_btn.text = "Play"
		play_btn.disabled = not is_loaded
		play_btn.add_theme_font_size_override("font_size", 8)
		play_btn.pressed.connect(func() -> void:
			if track_id.begins_with("jingle_"):
				audio_mgr.play_jingle(track_id)
			else:
				audio_mgr.play_music(track_id)
		)
		row.add_child(play_btn)
		content_vbox.add_child(row)

	# SFX Audition Grids
	for group_name in audio_mgr.SFX_GROUPS.keys():
		var header := Label.new()
		var ids: Array = audio_mgr.SFX_GROUPS[group_name]
		header.text = "%s SFX (%d)" % [group_name, ids.size()]
		header.add_theme_font_size_override("font_size", 9)
		header.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
		content_vbox.add_child(header)

		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 3)

		for sfx_id in ids:
			var id_str := String(sfx_id)
			var btn := Button.new()
			btn.text = id_str
			btn.custom_minimum_size = Vector2(98, 0)
			btn.add_theme_font_size_override("font_size", 7)
			btn.pressed.connect(func() -> void: _on_sfx_button_pressed(id_str, group_name))
			grid.add_child(btn)
		content_vbox.add_child(grid)


func _on_sfx_button_pressed(sfx_id: String, group_name: String) -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr == null:
		return
	if sfx_id.ends_with("_loop"):
		if audio_mgr.is_loop_playing(sfx_id):
			audio_mgr.stop_loop(sfx_id, 0.08)
		else:
			audio_mgr.start_loop(sfx_id, -10.0)
	elif sfx_id == "star_hud_land":
		audio_mgr.play_star_hud_land()
	elif group_name == "UI":
		audio_mgr.play_ui(sfx_id)
	else:
		audio_mgr.play_sfx(sfx_id)


func _on_stop_loops_pressed() -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("stop_all_loops"):
		audio_mgr.stop_all_loops()


func _on_stop_music_pressed() -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("stop_music"):
		audio_mgr.stop_music(0.25)


func _on_reload_pressed() -> void:
	var audio_mgr := get_node_or_null("/root/AudioManager")
	if audio_mgr != null and audio_mgr.has_method("reload_streams"):
		audio_mgr.reload_streams()
	_rebuild_ui()
