extends Camera2D

var look_ahead_x: float = 0.0
var _current_look_x: float = 0.0
var _intensity: float = 0.0
var _duration: float = 0.0
var _timer: float = 0.0


func _ready() -> void:
	add_to_group("main_camera")


func shake(intensity: float = 2.0, duration: float = 0.12) -> void:
	_intensity = maxf(_intensity, intensity)
	_duration = maxf(duration, 0.01)
	_timer = _duration


func _process(delta: float) -> void:
	_current_look_x = lerpf(_current_look_x, look_ahead_x, minf(1.0, delta * 4.5))
	var sx := 0.0
	var sy := 0.0
	if _timer > 0.0:
		_timer = maxf(0.0, _timer - delta)
		var decay := _timer / _duration
		var amt := _intensity * decay
		sx = randf_range(-amt, amt)
		sy = randf_range(-amt, amt)
		if _timer <= 0.0:
			_intensity = 0.0
	offset = Vector2(roundf(_current_look_x + sx), roundf(sy))
