@tool
extends Area2D

@export var zone_width: float = 144.0:
	set(v):
		zone_width = maxf(24.0, v)
		if is_node_ready():
			_sync_shape()
			queue_redraw()

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_sync_shape()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
	queue_redraw()


func _sync_shape() -> void:
	if collision_shape == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = Vector2(zone_width, 16.0)
	collision_shape.shape = rect
	collision_shape.position = Vector2(0.0, -6.0)


func _draw() -> void:
	var half := zone_width * 0.5
	# Crisp translucent icy glaze sheen flush with floor surface (y = 0)
	draw_rect(Rect2(-half, -1.0, zone_width, 4.0), Color(0.54, 0.88, 1.0, 0.72), true)
	draw_rect(Rect2(-half, -1.0, zone_width, 1.5), Color(0.92, 0.99, 1.0, 0.95), true)
	var x := -half + 6.0
	while x < half - 10.0:
		draw_line(Vector2(x, 0.0), Vector2(x + 8.0, 2.5), Color(1.0, 1.0, 1.0, 0.65), 1.0)
		x += 22.0


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("set_on_ice"):
		body.set_on_ice(true)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("set_on_ice"):
		body.set_on_ice(false)
