extends Area2D

const VFX_SHEET_PATH := "res://art/items/christmas_vfx.png"
const DUST_VFX_SCENE := preload("res://scenes/vfx/dust_vfx.tscn")

var direction: int = 1
var move_speed: float = 170.0
var damage: int = 1
var arena_min_x: float = 2560.0
var arena_max_x: float = 3070.0

var _life: float = 2.2
var _pulse_time: float = 0.0
var _dust_timer: float = 0.0
var _hit_player: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func configure(dir: int, speed: float = 170.0, dmg: int = 1, min_x: float = 2560.0, max_x: float = 3070.0) -> void:
	direction = 1 if dir >= 0 else -1
	move_speed = speed
	damage = dmg
	arena_min_x = min_x
	arena_max_x = max_x


func _ready() -> void:
	add_to_group("enemy_projectiles")
	sprite.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(64, 0, 64, 64))
	sprite.flip_h = direction < 0
	sprite.modulate = Color(0.68, 1.0, 0.88, 0.95)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_life -= delta
	_pulse_time += delta
	_dust_timer -= delta
	position.x += float(direction) * move_speed * delta
	sprite.scale = Vector2(0.36, 0.30 + sin(_pulse_time * 28.0) * 0.06)

	if _dust_timer <= 0.0:
		_dust_timer = 0.12
		var parent := get_parent() if get_parent() else get_tree().current_scene
		if parent != null:
			var vfx := DUST_VFX_SCENE.instantiate()
			vfx.global_position = global_position + Vector2(0.0, 6.0)
			parent.call_deferred("add_child", vfx)
			vfx.call_deferred("setup", "run_dust", direction < 0, 0.11)

	if _life <= 0.0 or global_position.x <= arena_min_x or global_position.x >= arena_max_x:
		_burst_out()


func _on_body_entered(body: Node) -> void:
	if _hit_player or body.is_in_group("enemies"):
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		_hit_player = true
		body.take_damage(damage, global_position.x, self)
		_burst_out()


func _burst_out() -> void:
	set_deferred("monitoring", false)
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent != null:
		var puff := Sprite2D.new()
		puff.texture = SpriteHelper.make_atlas(VFX_SHEET_PATH, Rect2(64, 0, 64, 64))
		puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		puff.scale = Vector2(0.30, 0.28)
		puff.modulate = Color(0.68, 1.0, 0.88, 0.95)
		puff.global_position = global_position
		puff.z_index = 4
		puff.tree_entered.connect(func() -> void:
			var tw := puff.create_tween()
			tw.set_parallel(true)
			tw.tween_property(puff, "scale", Vector2(0.46, 0.40), 0.20)
			tw.tween_property(puff, "modulate:a", 0.0, 0.20)
			tw.chain().tween_callback(puff.queue_free)
		, CONNECT_ONE_SHOT)
		parent.call_deferred("add_child", puff)
	queue_free()
