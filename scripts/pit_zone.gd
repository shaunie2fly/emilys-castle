extends Area2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body.name == "Emily" and body.has_method("respawn_from_hazard"):
		body.call_deferred("respawn_from_hazard")
