extends Node2D

@onready var label: Label = $Label


func setup(text: String, color: Color = Color.WHITE) -> void:
	label.text = text
	label.modulate = color
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 18.0, 0.6)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(queue_free)
