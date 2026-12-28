extends TileMapLayer

func _ready() -> void:
	for cell in get_used_cells():
		var ac := get_cell_atlas_coords(cell)
		if ac.x == 1 and (ac.y == 0 or ac.y == 1):
			var sid := get_cell_source_id(cell)
			var variant := _pick_variant(cell.x, cell.y)
			if variant > 0:
				set_cell(cell, sid, Vector2i(1 + variant * 3, ac.y))


func _pick_variant(x: int, y: int) -> int:
	var h := absi((x * 374761393 + y * 668265263) ^ ((x + 19) * (y + 37) * 1274126177))
	var r := h % 13
	if r < 5:
		return 0  # ~38% calm base
	if r < 7:
		return 1
	if r < 9:
		return 2
	if r < 11:
		return 3
	return 4
