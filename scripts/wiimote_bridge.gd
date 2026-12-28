extends Node

## Optional Nintendo Wii Remote (GDWiiInput v0.3.1) & gamepad bridge.
## Never references GDWiimoteServer / GDWiimote symbols statically so the game
## boots cleanly even without the GDExtension installed.

const SHAKE_G_THRESHOLD := 2.4
const SHAKE_COOLDOWN := 0.6
const DPAD_BRIDGE_SCRIPT := "res://tools/wiimote_dpad_bridge.py"

var sideways_mode: bool = true

var _server: Object = null
var _wiimote: Object = null
var _scan_thread: Thread = null
var _shake_cooldown: float = 0.0
var _sideways_applied: bool = false
var _joypad_defaults_backup: Dictionary = {}
var _native_wiimote_devices: Dictionary = {}
var _debug_input: bool = false

var _dpad_pid: int = -1
var _dpad_stdio: FileAccess = null
var _dpad_thread: Thread = null
var _dpad_stop: bool = false
var _dpad_device_id: int = 0
var _dpad_held_buttons: Dictionary = {}

const REMAPPED_ACTIONS := [
	"move_left", "move_right", "move_up", "move_down",
	"ui_left", "ui_right", "ui_up", "ui_down",
	"jump", "ui_accept", "attack", "toggle_broom",
	"interact", "pause", "ui_cancel",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_ui_cancel_start_button()
	_ensure_interact_back_button()
	_backup_joypad_defaults()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_scan_native_wiimotes()
	_print_connected_joypads()

	if ClassDB.class_exists("GDWiimoteServer") and Engine.has_singleton("GDWiimoteServer"):
		if DisplayServer.get_name() == "headless":
			print("[WiimoteBridge] GDWiimoteServer detected (headless mode — skipping Bluetooth scan).")
			return
		_server = Engine.get_singleton("GDWiimoteServer")
		print("[WiimoteBridge] GDWiimoteServer detected — scanning for paired Wii Remotes...")
		_scan_thread = Thread.new()
		_scan_thread.start(_thread_scan_wiimotes)
	else:
		print("[WiimoteBridge] GDWiiInput extension not installed — standard keyboard + gamepad mode active.")


func _ensure_ui_cancel_start_button() -> void:
	_ensure_joy_action_button("ui_cancel", JOY_BUTTON_START)


func _ensure_interact_back_button() -> void:
	_ensure_joy_action_button("interact", JOY_BUTTON_BACK)


func _ensure_joy_action_button(action: String, button_index: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button_index:
			return
	var btn := InputEventJoypadButton.new()
	btn.device = -1
	btn.button_index = button_index
	InputMap.action_add_event(action, btn)


func _backup_joypad_defaults() -> void:
	_joypad_defaults_backup.clear()
	for action in REMAPPED_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var joy_events: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				joy_events.append(ev.duplicate())
		_joypad_defaults_backup[action] = joy_events


func _print_connected_joypads() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		print("[Input] Connected joypads: none")
		return
	var names: Array[String] = []
	for dev_id in pads:
		names.append("#%d:%s" % [dev_id, Input.get_joy_name(dev_id)])
	print("[Input] Connected joypads: %s" % ", ".join(names))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F6:
			set_sideways_mode(not sideways_mode)
			print("[WiimoteBridge] sideways_mode -> %s" % str(sideways_mode))
		elif event.keycode == KEY_F7:
			_debug_input = not _debug_input
			print("[WiimoteBridge] input debug -> %s" % ("ON" if _debug_input else "OFF"))
		elif _debug_input:
			print("[WiimoteDebug] KEY code=%d phys=%d" % [event.keycode, event.physical_keycode])
	elif _debug_input and event is InputEventJoypadButton and event.pressed:
		print("[WiimoteDebug] JOY dev=%d btn=%d" % [event.device, event.button_index])


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected and _is_native_wiimote(device):
		if _register_native_wiimote_mapping(device, sideways_mode):
			if DisplayServer.get_name() != "headless" and GameState.rumble_enabled:
				Input.start_joy_vibration(device, 0.35, 0.5, 0.15)
	elif not connected:
		_native_wiimote_devices.erase(device)
		if _native_wiimote_devices.is_empty():
			_stop_evdev_dpad_bridge()
	var status := "connected" if connected else "disconnected"
	print("[Input] Joypad #%d (%s) %s" % [device, Input.get_joy_name(device), status])


func _is_native_wiimote(device: int) -> bool:
	var info: Dictionary = Input.get_joy_info(device)
	return String(info.get("raw_name", "")) == "Nintendo Wii Remote"


func _scan_native_wiimotes() -> void:
	for dev_id in Input.get_connected_joypads():
		if _is_native_wiimote(dev_id):
			if _register_native_wiimote_mapping(dev_id, sideways_mode):
				if DisplayServer.get_name() != "headless" and GameState.rumble_enabled:
					Input.start_joy_vibration(dev_id, 0.35, 0.5, 0.15)


func _register_native_wiimote_mapping(device: int, use_sideways: bool) -> bool:
	var guid := Input.get_joy_guid(device)
	if guid.is_empty():
		return false
	var state_key := "%s:%s" % [guid, str(use_sideways)]
	if _native_wiimote_devices.get(device, "") == state_key:
		return false
	# Godot joypad_linux.cpp scans BTN_JOYSTICK..KEY_MAX then BTN_MISC..BTN_JOYSTICK,
	# giving 7 buttons for hid-wiimote: b0=A, b1=B, b2=HOME, b3=+, b4=-, b5=1, b6=2.
	# D-Pad emits evdev KEY_UP/LEFT/RIGHT/DOWN (<0x100) via tools/wiimote_dpad_bridge.py.
	var layout := (
		"a:b6,x:b5,y:b0,leftshoulder:b1,start:b3,back:b4,guide:b2"
		if use_sideways
		else "a:b0,b:b1,guide:b2,start:b3,back:b4,x:b5,y:b6"
	)
	var mapping := "%s,Nintendo Wii Remote,%s,platform:Linux," % [guid, layout]
	Input.add_joy_mapping(mapping, true)
	_native_wiimote_devices[device] = state_key
	_start_evdev_dpad_bridge(device)
	print("[WiimoteBridge] Native Linux Wii Remote #%d detected (guid=%s, sideways=%s) — applied %s NES b0..b6 mapping." % [
		device, guid, str(use_sideways), "sideways" if use_sideways else "upright",
	])
	return true


func _find_wiimote_evdev_path() -> String:
	for i in range(128):
		var name_path := "/sys/class/input/event%d/device/name" % i
		if FileAccess.file_exists(name_path):
			var f := FileAccess.open(name_path, FileAccess.READ)
			if f != null:
				var dev_name := f.get_line().strip_edges()
				f.close()
				if dev_name == "Nintendo Wii Remote":
					return "/dev/input/event%d" % i
	return ""


func _start_evdev_dpad_bridge(device_id: int) -> void:
	if DisplayServer.get_name() == "headless" or _dpad_pid > 0:
		return
	if Input.get_joy_guid(device_id).ends_with("6880"):
		return
	var evdev_path := _find_wiimote_evdev_path()
	if evdev_path.is_empty():
		return
	var script_path := ProjectSettings.globalize_path(DPAD_BRIDGE_SCRIPT)
	var pipe := OS.execute_with_pipe("python3", ["-u", script_path, evdev_path])
	if pipe.is_empty() or int(pipe.get("pid", -1)) <= 0 or pipe.get("stdio", null) == null:
		return
	_dpad_pid = int(pipe["pid"])
	_dpad_stdio = pipe["stdio"] as FileAccess
	_dpad_device_id = device_id
	_dpad_stop = false
	_dpad_thread = Thread.new()
	_dpad_thread.start(_thread_read_evdev_dpad)
	print("[WiimoteBridge] Started Linux evdev D-Pad bridge on %s (pid=%d, sideways=%s)." % [
		evdev_path, _dpad_pid, str(sideways_mode),
	])


func _thread_read_evdev_dpad() -> void:
	while not _dpad_stop and _dpad_stdio != null and _dpad_stdio.is_open():
		var line := _dpad_stdio.get_line().strip_edges()
		if line.is_empty():
			if _dpad_stdio == null or _dpad_stdio.eof_reached():
				break
			continue
		if line == "READY":
			continue
		var parts := line.split(" ")
		if parts.size() == 2:
			var code := int(parts[0])
			var pressed := int(parts[1]) != 0
			call_deferred("_on_evdev_dpad_event", code, pressed)


func _on_evdev_dpad_event(code: int, pressed: bool) -> void:
	var btn := JOY_BUTTON_INVALID
	if sideways_mode:
		match code:
			103:
				btn = JOY_BUTTON_DPAD_LEFT
			108:
				btn = JOY_BUTTON_DPAD_RIGHT
			106:
				btn = JOY_BUTTON_DPAD_UP
			105:
				btn = JOY_BUTTON_DPAD_DOWN
	else:
		match code:
			103:
				btn = JOY_BUTTON_DPAD_UP
			108:
				btn = JOY_BUTTON_DPAD_DOWN
			105:
				btn = JOY_BUTTON_DPAD_LEFT
			106:
				btn = JOY_BUTTON_DPAD_RIGHT
	if btn == JOY_BUTTON_INVALID:
		return
	_dpad_held_buttons[btn] = pressed
	var ev := InputEventJoypadButton.new()
	ev.device = _dpad_device_id
	ev.button_index = btn
	ev.pressed = pressed
	Input.parse_input_event(ev)
	if _debug_input and pressed:
		print("[WiimoteDebug] DPAD evdev=%d -> btn=%d" % [code, btn])


func _release_held_dpad_buttons() -> void:
	for raw_btn in _dpad_held_buttons.keys():
		if bool(_dpad_held_buttons[raw_btn]):
			var ev := InputEventJoypadButton.new()
			ev.device = _dpad_device_id
			ev.button_index = int(raw_btn) as JoyButton
			ev.pressed = false
			Input.parse_input_event(ev)
	_dpad_held_buttons.clear()


func _stop_evdev_dpad_bridge() -> void:
	_release_held_dpad_buttons()
	_dpad_stop = true
	if _dpad_pid > 0:
		OS.kill(_dpad_pid)
	if _dpad_thread != null and _dpad_thread.is_started():
		_dpad_thread.wait_to_finish()
	_dpad_thread = null
	if _dpad_stdio != null and _dpad_stdio.is_open():
		_dpad_stdio.close()
	_dpad_stdio = null
	_dpad_pid = -1


func _thread_scan_wiimotes() -> void:
	if _server != null:
		_server.call("initialize_connection")
	call_deferred("_on_scan_complete")


func _on_scan_complete() -> void:
	if _scan_thread != null and _scan_thread.is_started():
		_scan_thread.wait_to_finish()
		_scan_thread = null
	if _server == null:
		return

	var remotes: Variant = _server.call("finalize_connection")
	if not (remotes is Array) or remotes.is_empty():
		print("[WiimoteBridge] No Wii Remotes found — standard keyboard + gamepad mode active.")
		return

	_wiimote = remotes[0]
	if _wiimote == null:
		return
	_wiimote.call("set_leds", [1])
	_wiimote.call("set_motion_sensing", true)
	if GameState.rumble_enabled:
		_wiimote.call("pulse_rumble", 150.0)
	if _wiimote.has_signal("wiimote_disconnected"):
		_wiimote.connect("wiimote_disconnected", _on_wiimote_disconnected)

	_apply_wiimote_bindings(sideways_mode)
	print("[WiimoteBridge] Wii Remote 1 connected (LED 1 ON, sideways_mode=%s, shake-to-broom ready)." % str(sideways_mode))


func _on_wiimote_disconnected(_dev_id: int) -> void:
	_wiimote = null
	_apply_wiimote_bindings(false)
	print("[WiimoteBridge] Wii Remote disconnected — restored standard gamepad bindings.")


func set_sideways_mode(enabled: bool) -> void:
	_release_held_dpad_buttons()
	sideways_mode = enabled
	for dev_id in _native_wiimote_devices.keys():
		_register_native_wiimote_mapping(int(dev_id), enabled)
	if _wiimote != null or _sideways_applied:
		_apply_wiimote_bindings(enabled)


func _apply_wiimote_bindings(use_sideways: bool) -> void:
	_sideways_applied = use_sideways
	if not use_sideways:
		for action in _joypad_defaults_backup.keys():
			_replace_joypad_events(action, _joypad_defaults_backup[action])
		return

	var stick_left := _make_axis(JOY_AXIS_LEFT_X, -1.0)
	var stick_right := _make_axis(JOY_AXIS_LEFT_X, 1.0)
	var stick_up := _make_axis(JOY_AXIS_LEFT_Y, -1.0)
	var stick_down := _make_axis(JOY_AXIS_LEFT_Y, 1.0)

	# Sideways NES-style Wiimote hold (D-Pad left, 1/2 right) in GDWiiInput v0.3.1:
	# Physical Up/Down/Right/Left = JOY_BUTTON_DPAD_UP(11)/DOWN(12)/RIGHT(14)/LEFT(13)
	_replace_joypad_events("move_left", [_make_joy_btn(JOY_BUTTON_DPAD_UP), stick_left])
	_replace_joypad_events("ui_left", [_make_joy_btn(JOY_BUTTON_DPAD_UP), stick_left])
	_replace_joypad_events("move_right", [_make_joy_btn(JOY_BUTTON_DPAD_DOWN), stick_right])
	_replace_joypad_events("ui_right", [_make_joy_btn(JOY_BUTTON_DPAD_DOWN), stick_right])
	_replace_joypad_events("move_up", [_make_joy_btn(JOY_BUTTON_DPAD_RIGHT), stick_up])
	_replace_joypad_events("ui_up", [_make_joy_btn(JOY_BUTTON_DPAD_RIGHT), stick_up])
	_replace_joypad_events("move_down", [_make_joy_btn(JOY_BUTTON_DPAD_LEFT), stick_down])
	_replace_joypad_events("ui_down", [_make_joy_btn(JOY_BUTTON_DPAD_LEFT), stick_down])

	# Physical 2 = JOY_BUTTON_Y(3) -> Jump / UI Accept; Physical 1 = JOY_BUTTON_X(2) -> Attack
	_replace_joypad_events("jump", [_make_joy_btn(JOY_BUTTON_Y)])
	_replace_joypad_events("ui_accept", [_make_joy_btn(JOY_BUTTON_Y)])
	_replace_joypad_events("attack", [_make_joy_btn(JOY_BUTTON_X)])
	# Physical A/B -> Toggle Broom
	_replace_joypad_events("toggle_broom", [_make_joy_btn(JOY_BUTTON_A), _make_joy_btn(JOY_BUTTON_B)])
	# Physical + = JOY_BUTTON_START(6) -> Pause / Cancel; Physical - = JOY_BUTTON_BACK(4) -> Interact
	_replace_joypad_events("pause", [_make_joy_btn(JOY_BUTTON_START)])
	_replace_joypad_events("ui_cancel", [_make_joy_btn(JOY_BUTTON_START)])
	_replace_joypad_events("interact", [_make_joy_btn(JOY_BUTTON_BACK)])


func _replace_joypad_events(action: String, new_joy_events: Array) -> void:
	if not InputMap.has_action(action):
		return
	var keep_events: Array[InputEvent] = []
	for ev in InputMap.action_get_events(action):
		if not (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
			keep_events.append(ev)
	InputMap.action_erase_events(action)
	for ev in keep_events:
		InputMap.action_add_event(action, ev)
	for ev in new_joy_events:
		InputMap.action_add_event(action, ev)


func _make_joy_btn(button_index: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button_index
	return ev


func _make_axis(axis: JoyAxis, axis_value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = axis_value
	return ev


func _process(delta: float) -> void:
	if _shake_cooldown > 0.0:
		_shake_cooldown = maxf(0.0, _shake_cooldown - delta)
	if _wiimote == null or _shake_cooldown > 0.0:
		return
	if get_tree().paused or GameState.dialogue_active or not GameState.has_broom:
		return

	var accel_var: Variant = _wiimote.call("get_accel")
	if accel_var is Vector3 and accel_var.length() > SHAKE_G_THRESHOLD:
		_shake_cooldown = SHAKE_COOLDOWN
		var scene := get_tree().current_scene
		if scene != null:
			var emily := scene.find_child("Emily", true, false)
			if emily != null and emily.has_method("try_toggle_broom"):
				emily.try_toggle_broom()


func is_wiimote_connected() -> bool:
	return _wiimote != null


func pulse_rumble(duration_sec: float) -> void:
	if _wiimote == null or duration_sec <= 0.0:
		return
	_wiimote.call("pulse_rumble", duration_sec * 1000.0)


func _exit_tree() -> void:
	_stop_evdev_dpad_bridge()
	if _scan_thread != null and _scan_thread.is_started():
		_scan_thread.wait_to_finish()
		_scan_thread = null
	if _server != null and _wiimote != null:
		_server.call("disconnect_wiimotes")
	_wiimote = null
