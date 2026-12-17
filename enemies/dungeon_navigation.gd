extends Node
## AP2DS - Shared grid pathfinding for enemies. Must be a direct child of the dungeon generator node.
## Rebuilds its A* grid from the dungeon's floor tiles every time a dungeon is generated.

var dungeon: Node
var grid := AStarGrid2D.new()

func _ready() -> void:
	add_to_group("dungeon_navigation")
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[Navigation] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	var w: int = dungeon.dungeon_width
	var h: int = dungeon.dungeon_height
	grid = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, w, h)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER     # no corner cutting through walls
	grid.update()
	for y in range(h):
		for x in range(w):
			if not dungeon.is_walkable_tile(Vector2i(x, y)):
				grid.set_point_solid(Vector2i(x, y), true)   # walls and empty space block paths


## Returns waypoints (world positions, tile centres) from `from_world` to `to_world`, or an empty array.
func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	var ts := float(dungeon.tile_size)
	var a := Vector2i((dungeon.to_local(from_world) / ts).floor())
	var b := Vector2i((dungeon.to_local(to_world) / ts).floor())
	if not grid.region.has_point(a) or not grid.region.has_point(b):
		return result
	if grid.is_point_solid(a) or grid.is_point_solid(b):
		return result
	var ids := grid.get_id_path(a, b)
	for i in range(1, ids.size()):           # skip index 0: the cell we're already standing in
		result.append(dungeon.to_global((Vector2(ids[i]) + Vector2(0.5, 0.5)) * ts))
	return result

func block_tile(tile: Vector2i) -> void:
	if grid.region.has_point(tile):
		grid.set_point_solid(tile, true)
