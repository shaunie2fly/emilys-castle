@tool
extends Node2D

@export var end_offset: Vector2 = Vector2(180.0, 0.0):
	set(v):
		end_offset = v
		queue_redraw()
@export var sag_amount: float = 20.0:
	set(v):
		sag_amount = v
		queue_redraw()
@export var bulb_count: int = 9:
	set(v):
		bulb_count = maxi(2, v)
		queue_redraw()
@export var twinkle_speed: float = 3.2

const BULB_COLORS: Array[Color] = [
	Color(1.0, 0.30, 0.42, 1.0),
	Color(1.0, 0.88, 0.32, 1.0),
	Color(0.38, 0.90, 1.0, 1.0),
	Color(0.46, 0.98, 0.62, 1.0),
]

var _time: float = 0.0


func _ready() -> void:
	z_index = -1
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta * twinkle_speed
	queue_redraw()


func _curve_point(t: float) -> Vector2:
	var p := end_offset * t
	p.y += sin(t * PI) * sag_amount
	return p


func _draw() -> void:
	var steps := 18
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		pts.append(_curve_point(float(i) / float(steps)))
	draw_polyline(pts, Color(0.11, 0.25, 0.19, 0.95), 2.0)

	for i in range(bulb_count):
		var t := float(i + 1) / float(bulb_count + 1)
		var pos := _curve_point(t) + Vector2(0.0, 2.0)
		var base_col := BULB_COLORS[i % BULB_COLORS.size()]
		var pulse := 0.72 + 0.28 * sin(_time + float(i) * 1.35)
		draw_circle(pos, 5.2, Color(base_col.r, base_col.g, base_col.b, 0.22 * pulse))
		draw_rect(Rect2(pos.x - 1.5, pos.y - 1.5, 3.0, 3.0), base_col)
		draw_rect(Rect2(pos.x - 0.5, pos.y - 1.0, 1.5, 1.5), Color(1.0, 1.0, 0.94, 0.9 * pulse))
