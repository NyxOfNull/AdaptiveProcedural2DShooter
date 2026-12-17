extends Node2D
## AP2DS - Places enemies in rooms after each dungeon is generated.
## Must be a direct child of the dungeon generator node.

## The spawn table. Each entry = enemy scene + first level it appears on + how common it is.
@export var enemy_pool: Array[EnemyEntry] = []
## Used only when there is no LevelManager (it normally provides the counts per level).
@export_range(0, 6) var min_per_room: int = 1
@export_range(0, 6) var max_per_room: int = 2
@export var skip_start_room: bool = true
@export var xp_orb_scene: PackedScene

var dungeon: Node


func _ready() -> void:
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[EnemySpawner] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	for child in get_children():
		child.queue_free()                   # old enemies (and their bullets) disappear
	_spawn()


func _spawn() -> void:
	if enemy_pool.is_empty():
		push_warning("[EnemySpawner] The Enemy Pool is empty.")
		return

	# Own random stream from the dungeon seed: same seed = same enemies, and the
	# generator's own random numbers are never touched.
	var rng := RandomNumberGenerator.new()
	rng.seed = dungeon.current_seed * 17 + 104729

	var manager := get_tree().get_first_node_in_group("level_manager")
	var lo := min_per_room
	var hi := max_per_room
	var level := 1
	if manager != null:
		var counts: Vector2i = manager.enemy_counts()
		lo = counts.x
		hi = counts.y
		level = manager.level

	var start_id: int = dungeon.get_start_room_id()
	for id in range(dungeon.rooms.size()):
		if skip_start_room and id == start_id:
			continue
		if manager != null and manager.is_boss_level() and id == dungeon.get_exit_room_id():
			continue                          # the boss fights alone in the exit room
		var rect: Rect2i = dungeon.get_room_rect_tiles(id).grow(-1)   # keep off the wall edges
		var count := rng.randi_range(mini(lo, hi), hi)
		for k in range(count):
			var cell := Vector2i(
				rng.randi_range(rect.position.x, rect.end.x - 1),
				rng.randi_range(rect.position.y, rect.end.y - 1))
			var entry := _pick_entry(rng, level)
			if entry == null:
				continue
			var enemy := entry.scene.instantiate() as Enemy
			if enemy == null:
				push_error("[EnemySpawner] An enemy scene's root must use a script extending Enemy.")
				return
			enemy.position = (Vector2(cell) + Vector2(0.5, 0.5)) * float(dungeon.tile_size)
			add_child(enemy)
			if enemy.xp_orb_scene == null:
				enemy.xp_orb_scene = xp_orb_scene
			if manager != null:
				manager.scale_enemy(enemy)


# Weighted random pick among the entries whose min_level has been reached.
func _pick_entry(rng: RandomNumberGenerator, level: int) -> EnemyEntry:
	var allowed: Array[EnemyEntry] = []
	var total := 0.0
	for entry in enemy_pool:
		if entry != null and entry.scene != null and entry.min_level <= level:
			allowed.append(entry)
			total += maxf(entry.weight, 0.0)
	if allowed.is_empty() or total <= 0.0:
		return null
	var roll := rng.randf() * total
	for entry in allowed:
		roll -= maxf(entry.weight, 0.0)
		if roll <= 0.0:
			return entry
	return allowed.back()
