extends Area2D

var velocity: Vector2 = Vector2(-140.0, 0.0)
var fall_gravity: float = 0.0
var damage: int = 1

var _life: float = 3.2
var _hue_time: float = 0.0
var _impacted: bool = false

@onready var halo: Polygon2D = $Halo
@onready var core: Polygon2D = $Core


func configure(vel: Vector2, grav: float = 0.0, dmg: int = 1) -> void:
	velocity = vel
	fall_gravity = grav
	damage = dmg


func _ready() -> void:
	add_to_group("enemy_projectiles")
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _impacted:
		return
	_life -= delta
	_hue_time += delta * 2.4
	if _life <= 0.0:
		queue_free()
		return
	velocity.y += fall_gravity * delta
	position += velocity * delta
	halo.color = Color.from_hsv(fmod(_hue_time, 1.0), 0.78, 1.0, 0.92)
	halo.rotation += delta * 6.0
	core.rotation -= delta * 8.0


func _on_body_entered(body: Node) -> void:
	if _impacted or body.is_in_group("enemies"):
		return
	if body.is_in_group("player"):
		_impacted = true
		set_deferred("monitoring", false)
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position.x, self)
		_spawn_burst()
		queue_free()
	elif body is TileMapLayer or (body is CollisionObject2D and (body.collision_layer & 1)):
		_impacted = true
		set_deferred("monitoring", false)
		_spawn_burst()
		queue_free()


func _spawn_burst() -> void:
	var parent := get_parent() if get_parent() else get_tree().current_scene
	if parent == null:
		return
	var pop := Polygon2D.new()
	pop.z_index = 5
	pop.color = halo.color
	pop.polygon = PackedVector2Array([-6, 0, -2, -2, 0, -6, 2, -2, 6, 0, 2, 2, 0, 6, -2, 2])
	pop.global_position = global_position
	pop.tree_entered.connect(func() -> void:
		var tw := pop.create_tween()
		tw.set_parallel(true)
		tw.tween_property(pop, "scale", Vector2(1.8, 1.8), 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(pop, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(pop.queue_free)
	, CONNECT_ONE_SHOT)
	parent.call_deferred("add_child", pop)
