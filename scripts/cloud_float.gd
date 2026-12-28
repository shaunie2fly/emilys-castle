extends Sprite2D

@export var bob_amplitude: float = 3.0
@export var bob_speed: float = 0.7
@export var phase_offset: float = 0.0

var _base_y: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	_base_y = position.y


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * bob_speed + phase_offset) * bob_amplitude
