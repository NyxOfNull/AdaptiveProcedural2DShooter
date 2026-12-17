extends Node2D
## AP2DS - Places props and wall decorations in rooms after each dungeon is generated.
## Direct child of the dungeon generator node. Put it BELOW Navigation, PickupSpawner and EnemySpawner.
## It uses every PropEntry .tres found in the Entries Folder (drop a new one there to add a prop).

@export_dir var entries_folder: String = "res://props/entries"
## Props per floor tile (a room of 36 tiles at 0.035 gets about 1).
@export_range(0.0, 0.2, 0.005) var density: float = 0.035
@export_range(0, 12) var min_per_room: int = 1
@export_range(0, 12) var max_per_room: int = 6
@export_range(0, 6) var wall_decor_per_room: int = 2
## Tiles kept free in front of every doorway.
@export_range(0, 4) var door_clear_radius: int = 2

const NONE := Vector2i(-1, -1)

var dungeon: Node
var _entries: Array[PropEntry] = []


func _ready() -> void:
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[PropSpawner] Must be a direct child of the dungeon generator node.")
		return
	_load_entries()
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _load_entries() -> void:
	_entries.clear()
	var files := DirAccess.get_files_at(entries_folder)
	files.sort()                                     # same order everywhere = reproducible
	for file in files:
		var clean := file.trim_suffix(".remap")      # exported games list resources as *.remap
		if not (clean.ends_with(".tres") or clean.ends_with(".res")):
			continue
		var res := load(entries_folder.path_join(clean))
		if res is PropEntry:
			_entries.append(res)
	if _entries.is_empty():
		push_warning("[PropSpawner] No PropEntry files found in %s" % entries_folder)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	for child in get_children():
		child.queue_free()
	if _entries.is_empty():
		return
	var rng := RandomNumberGenerator.new()           # own stream: same seed = same props
	rng.seed = dungeon.current_seed * 13 + 7331
	var manager := get_tree().get_first_node_in_group("level_manager")
	var level: int = manager.level if manager != null else 1
	var nav := get_tree().get_first_node_in_group("dungeon_navigation")
	var avoid := _avoid_points()
	var special := [dungeon.get_start_room_id(), dungeon.get_exit_room_id()]
	for room in dungeon.rooms:
		_populate_room(room, rng, level, nav, avoid, room.id in special)


func _populate_room(room, rng: RandomNumberGenerator, level: int, nav: Node, avoid: Array[Vector2i], keep_center: bool) -> void:
	var r: Rect2i = room.rect
	var ts := float(dungeon.tile_size)
	var used := {}          # PropEntry -> how many were placed in this room
	var blocked := {}       # tiles that must stay free: in front of doors, spawn / portal spot
	var occupied := {}      # tiles taken by any prop
	var solid := {}         # tiles taken by solid props

	for d in room.door_tiles:
		for dx in range(-door_clear_radius, door_clear_radius + 1):
			for dy in range(-door_clear_radius, door_clear_radius + 1):
				blocked[d + Vector2i(dx, dy)] = true
	if keep_center:
		var c := r.get_center()
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				blocked[c + Vector2i(dx, dy)] = true

	# --- wall decorations on the top wall's face (never solid)
	var taken_x: Array[int] = []
	for i in range(wall_decor_per_room):
		var entry := _pick(_usable(true, level, used), rng)
		if entry == null:
			break
		for attempt in range(6):
			var x := _ri(rng, r.position.x + 1, r.end.x - 2)
			var tile := Vector2i(x, r.position.y - 1)
			if dungeon.is_walkable_tile(tile) or _near(taken_x, x, 2):
				continue
			var deco := entry.scene.instantiate() as Node2D
			if deco == null:
				break
			deco.position = (Vector2(tile) + Vector2(0.5, 1.0)) * ts
			add_child(deco)
			taken_x.append(x)
			used[entry] = int(used.get(entry, 0)) + 1
			break

	# --- floor props
	var count := clampi(roundi(r.size.x * r.size.y * density), min_per_room, max_per_room)
	for i in range(count):
		var entry := _pick(_usable(false, level, used), rng)
		if entry == null:
			break
		var inst := entry.scene.instantiate() as Node2D
		if inst == null:
			continue
		var is_solid := inst is CollisionObject2D
		var cell := _find_cell(entry, r, rng, blocked, occupied, solid, avoid, is_solid)
		if cell == NONE:
			inst.free()
			continue
		var f := entry.footprint
		inst.position = (Vector2(cell) + Vector2(f.x * 0.5, f.y)) * ts      # base = bottom centre
		add_child(inst)
		used[entry] = int(used.get(entry, 0)) + 1
		for fx in range(f.x):
			for fy in range(f.y):
				var c2 := cell + Vector2i(fx, fy)
				occupied[c2] = true
				if is_solid:
					solid[c2] = true
					if nav != null:
						nav.block_tile(c2)       # enemies path around it


# Entries that may still be used: right kind (wall / floor), unlocked at this level, under their cap.
func _usable(wall: bool, level: int, used: Dictionary) -> Array[PropEntry]:
	var out: Array[PropEntry] = []
	for e in _entries:
		if e.scene == null or e.min_level > level:
			continue
		if (e.placement == PropEntry.Placement.WALL_FACE) != wall:
			continue
		if int(used.get(e, 0)) >= e.max_per_room:
			continue
		out.append(e)
	return out


func _pick(list: Array[PropEntry], rng: RandomNumberGenerator) -> PropEntry:
	var total := 0.0
	for e in list:
		total += maxf(e.weight, 0.0)
	if total <= 0.0:
		return null
	var roll := rng.randf() * total
	for e in list:
		roll -= maxf(e.weight, 0.0)
		if roll <= 0.0:
			return e
	return list.back()


# Top-left tile for the prop, or NONE if nothing suitable was found after a few tries.
func _find_cell(entry: PropEntry, r: Rect2i, rng: RandomNumberGenerator, blocked: Dictionary, occupied: Dictionary,
		solid: Dictionary, avoid: Array[Vector2i], is_solid: bool) -> Vector2i:
	var f := entry.footprint
	var inner := r.grow(-1)
	for attempt in range(24):
		var cell := NONE
		match entry.placement:
			PropEntry.Placement.WALL_EDGE:
				cell = _edge_cell(r, rng, f)
			PropEntry.Placement.CORNER:
				cell = _corner_cell(r, rng, f)
			PropEntry.Placement.CENTER:
				cell = r.get_center() - f / 2 + Vector2i(_ri(rng, -1, 1), _ri(rng, -1, 1))
			_:
				if inner.size.x < f.x or inner.size.y < f.y:
					return NONE
				cell = Vector2i(_ri(rng, inner.position.x, inner.end.x - f.x), _ri(rng, inner.position.y, inner.end.y - f.y))
		if _cell_ok(cell, f, r, blocked, occupied, solid, avoid, is_solid):
			return cell
	return NONE


func _edge_cell(r: Rect2i, rng: RandomNumberGenerator, f: Vector2i) -> Vector2i:
	match rng.randi_range(0, 3):
		0:
			return Vector2i(_ri(rng, r.position.x + 1, r.end.x - f.x - 1), r.position.y)
		1:
			return Vector2i(_ri(rng, r.position.x + 1, r.end.x - f.x - 1), r.end.y - f.y)
		2:
			return Vector2i(r.position.x, _ri(rng, r.position.y + 1, r.end.y - f.y - 1))
	return Vector2i(r.end.x - f.x, _ri(rng, r.position.y + 1, r.end.y - f.y - 1))


func _corner_cell(r: Rect2i, rng: RandomNumberGenerator, f: Vector2i) -> Vector2i:
	match rng.randi_range(0, 3):
		0:
			return r.position
		1:
			return Vector2i(r.end.x - f.x, r.position.y)
		2:
			return Vector2i(r.position.x, r.end.y - f.y)
	return Vector2i(r.end.x - f.x, r.end.y - f.y)


# Solid props never touch each other (even diagonally), so a room can never be walled off by props.
func _cell_ok(cell: Vector2i, f: Vector2i, r: Rect2i, blocked: Dictionary, occupied: Dictionary,
		solid: Dictionary, avoid: Array[Vector2i], is_solid: bool) -> bool:
	for fx in range(f.x):
		for fy in range(f.y):
			var c := cell + Vector2i(fx, fy)
			if not r.has_point(c) or blocked.has(c) or occupied.has(c):
				return false
			if is_solid:
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						if solid.has(c + Vector2i(dx, dy)):
							return false
				for a in avoid:
					if absi(a.x - c.x) <= 1 and absi(a.y - c.y) <= 1:
						return false
	return true


# Tiles holding enemies and pickups: solid props keep one tile away from them.
func _avoid_points() -> Array[Vector2i]:
	var pts: Array[Vector2i] = []
	var ts := float(dungeon.tile_size)
	for group in ["enemies", "pickups"]:
		for n in get_tree().get_nodes_in_group(group):
			var node := n as Node2D
			if node != null:
				pts.append(Vector2i((dungeon.to_local(node.global_position) / ts).floor()))
	return pts


func _near(list: Array[int], x: int, distance: int) -> bool:
	for v in list:
		if absi(v - x) <= distance:
			return true
	return false


# randi_range that tolerates an empty range (returns the lower bound).
func _ri(rng: RandomNumberGenerator, a: int, b: int) -> int:
	return a if b <= a else rng.randi_range(a, b)
