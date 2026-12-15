extends Node2D
## AP2DS - Scatters item pickups in rooms after each dungeon is generated.
## Must be a direct child of the dungeon generator node.

@export var pickup_scene: PackedScene
@export var loot_pool: Array[ItemData] = []
@export_range(0, 12) var pickups_per_dungeon: int = 4
@export var skip_start_room: bool = true

var dungeon: Node


func _ready() -> void:
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[PickupSpawner] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	for child in get_children():
		child.queue_free()                     # remove the previous dungeon's pickups
	_spawn()


func _spawn() -> void:
	if pickup_scene == null or loot_pool.is_empty():
		push_warning("[PickupSpawner] Assign a Pickup Scene and at least one Loot Pool item.")
		return

	# Own random generator, derived from the dungeon seed: same seed = same pickups,
	# and the generator's own random numbers are never touched.
	var rng := RandomNumberGenerator.new()
	rng.seed = dungeon.current_seed * 31 + 7919

	var start_id: int = dungeon.get_start_room_id()
	var candidates: Array[int] = []
	for id in range(dungeon.rooms.size()):
		if skip_start_room and id == start_id:
			continue
		candidates.append(id)

	# Fisher-Yates shuffle with our own rng.
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var count := mini(pickups_per_dungeon, candidates.size())
	for k in range(count):
		var rect: Rect2i = dungeon.get_room_rect_tiles(candidates[k]).grow(-1)   # stay off the wall edges
		var cell := Vector2i(
			rng.randi_range(rect.position.x, rect.end.x - 1),
			rng.randi_range(rect.position.y, rect.end.y - 1))
		var item: ItemData = loot_pool[rng.randi_range(0, loot_pool.size() - 1)]

		var pickup := pickup_scene.instantiate() as Pickup
		if pickup == null:
			push_error("[PickupSpawner] The pickup scene's root must use pickup.gd.")
			return
		pickup.item = item                     # set before add_child so _ready sees it
		pickup.position = (Vector2(cell) + Vector2(0.5, 0.5)) * float(dungeon.tile_size)
		add_child(pickup)
