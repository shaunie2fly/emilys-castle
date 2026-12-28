class_name SpriteHelper
extends RefCounted

## Build a SpriteFrames resource from an array of animation definitions.
## Each entry supports:
##   name: String, texture_path: String, cols: int, rows: int, row: int,
##   frames: Array[int] (optional, defaults to 0..cols-1),
##   fps: float (default 10.0), loop: bool (default true)
static func build_sprite_frames(entries: Array) -> SpriteFrames:
	var sprite_frames := SpriteFrames.new()
	if sprite_frames.has_animation("default"):
		sprite_frames.remove_animation("default")

	var tex_cache := {}
	for entry in entries:
		var anim_name: String = entry["name"]
		var tex_path: String = entry["texture_path"]
		var cols: int = entry.get("cols", 4)
		var rows: int = entry.get("rows", 4)
		var row: int = entry.get("row", 0)
		var fps: float = entry.get("fps", 10.0)
		var loop: bool = entry.get("loop", true)
		var frame_cols: Array = entry.get("frames", range(cols))

		var tex: Texture2D
		if tex_cache.has(tex_path):
			tex = tex_cache[tex_path]
		else:
			tex = load(tex_path)
			tex_cache[tex_path] = tex

		sprite_frames.add_animation(anim_name)
		sprite_frames.set_animation_speed(anim_name, fps)
		sprite_frames.set_animation_loop(anim_name, loop)

		var tex_w := tex.get_width()
		var tex_h := tex.get_height()
		var cell_w := int(floor(float(tex_w) / float(cols)))
		var cell_h := int(floor(float(tex_h) / float(rows)))

		if entry.has("indices"):
			var indices: Array = entry["indices"]
			for idx in indices:
				var col: int = int(idx) % cols
				var r: int = int(idx) / cols
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				var x0 := int(round(float(col) * float(tex_w) / float(cols)))
				var y0 := int(round(float(r) * float(tex_h) / float(rows)))
				atlas.region = Rect2(x0, y0, cell_w, cell_h)
				sprite_frames.add_frame(anim_name, atlas)
		else:
			for col in frame_cols:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				var x0 := int(round(float(col) * float(tex_w) / float(cols)))
				var y0 := int(round(float(row) * float(tex_h) / float(rows)))
				atlas.region = Rect2(x0, y0, cell_w, cell_h)
				sprite_frames.add_frame(anim_name, atlas)

	return sprite_frames


static func make_atlas(texture_path: String, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(texture_path)
	atlas.region = region
	return atlas
