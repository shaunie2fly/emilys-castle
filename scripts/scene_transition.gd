extends CanvasLayer

var _busy: bool = false

@onready var fade_rect: ColorRect = $FadeRect


func _ready() -> void:
	fade_rect.color = Color(0.08, 0.04, 0.14, 0.0)


func transition_to(scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	var tw_in := create_tween()
	tw_in.tween_property(fade_rect, "color:a", 0.0, 0.35)
	await tw_in.finished
	_busy = false
