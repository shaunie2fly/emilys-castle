extends AnimatedSprite2D

const VFX_OFFSETS := {
	"run_dust": -55.0,
	"jump_dust": -70.0,
	"land_dust": -46.0,
	"broom_sparkles": 0.0,
	"comet_impact": 0.0,
	"starlight_portal": 0.0,
	"starlight_pop": 0.0,
}


func _ready() -> void:
	sprite_frames = SpriteHelper.build_sprite_frames([
		{
			"name": "run_dust",
			"texture_path": "res://art/items/Movement_Dust_VFX_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 0,
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "jump_dust",
			"texture_path": "res://art/items/Movement_Dust_VFX_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 1,
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "land_dust",
			"texture_path": "res://art/items/Movement_Dust_VFX_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 2,
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "broom_sparkles",
			"texture_path": "res://art/items/Movement_Dust_VFX_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "comet_impact",
			"texture_path": "res://art/items/Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"row": 3,
			"fps": 14.0,
			"loop": false,
		},
		{
			"name": "starlight_portal",
			"texture_path": "res://art/items/Freed_Cube_Star_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"indices": [0, 1, 2, 3],
			"fps": 12.0,
			"loop": false,
		},
		{
			"name": "starlight_pop",
			"texture_path": "res://art/items/Freed_Cube_Star_Spritesheet.png",
			"cols": 4,
			"rows": 4,
			"indices": [12, 13, 14, 15],
			"fps": 15.0,
			"loop": false,
		},
	])
	animation_finished.connect(queue_free)


func setup(anim_name: String, flip_left: bool = false, vfx_scale: float = 0.14, tint: Color = Color.WHITE) -> void:
	flip_h = flip_left
	scale = Vector2(vfx_scale, vfx_scale)
	offset.y = VFX_OFFSETS.get(anim_name, 0.0)
	modulate = tint
	play(anim_name)
