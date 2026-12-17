class_name RoomLocker
extends Node2D
## AP2DS - Locks a room's doors when the player is inside with enemies alive,
## and opens them again when every enemy in the room is dead.
## Must be a direct child of the dungeon generator node.

signal room_locked(room_id: int)
signal room_cleared(room_id: int)

@export var door_scene: PackedScene
## The player must be this many tiles inside the room before it locks (so a door never closes on them).
@export_range(1, 3) var lock_margin_tiles: int = 1
## Doors open anyway after this many seconds (0 = never). A safety net against a stuck enemy.
@export var failsafe_seconds: float = 120.0
## Sleeping enemies in the room wake up when it locks.
@export var wake_enemies_on_lock: bool = true

var dungeon: Node
var player: Node2D
var locked_room: int = -1
var enemies_left: int = 0

var _doors: Dictionary = {}        # room id -> Array of RoomDoor
var _cleared: Dictionary = {}      # room id -> true
var _lock_time := 0.0


func _ready() -> void:
	add_to_group("room_locker")
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[RoomLocker] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _unhandled_input(event: InputEvent) -> void:
	# Developer shortcut: O = open the doors of the locked room.
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_O and Dev.enabled() and locked_room >= 0:
		_unlock(locked_room)


# Rebuilds one door node per door tile of every room (all start open).
func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	for child in get_children():
		child.queue_free()
	_doors.clear()
	_cleared.clear()
	locked_room = -1
	enemies_left = 0
	if door_scene == null:
		push_warning("[RoomLocker] Assign the Door Scene in the Inspector.")
		return
	var ts := float(dungeon.tile_size)
	for room in dungeon.rooms:
		var list: Array = []
		for tile in room.door_tiles:
			var door := door_scene.instantiate() as RoomDoor
			if door == null:
				push_error("[RoomLocker] The door scene's root must use room_door.gd.")
				return
			door.position = (Vector2(tile) + Vector2(0.5, 0.5)) * ts
			add_child(door)
			list.append(door)
		_doors[room.id] = list


func _physics_process(delta: float) -> void:
	if dungeon == null:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node2D
		if player == null:
			return
	if locked_room >= 0:
		_lock_time += delta
		enemies_left = _enemies_in(locked_room).size()
		var timed_out := failsafe_seconds > 0.0 and _lock_time >= failsafe_seconds
		if enemies_left == 0 or timed_out:
			_unlock(locked_room)
		return
	if "dead" in player and player.dead:
		return
	var id := _room_with_player()
	if id < 0 or _cleared.has(id):
		return
	if _enemies_in(id).is_empty():
		_cleared[id] = true                    # an empty room never locks
	else:
		_lock(id)


func _lock(id: int) -> void:
	locked_room = id
	_lock_time = 0.0
	for door in _doors.get(id, []):
		door.set_closed(true)
	if wake_enemies_on_lock:
		for e in _enemies_in(id):
			e.wake()
	enemies_left = _enemies_in(id).size()
	Sfx.play("door_close")
	room_locked.emit(id)


func _unlock(id: int) -> void:
	for door in _doors.get(id, []):
		door.set_closed(false)
	_cleared[id] = true
	locked_room = -1
	enemies_left = 0
	Sfx.play("door_open")
	Sfx.play("room_clear", -2.0)
	room_cleared.emit(id)


# The room whose floor (minus the margin) contains the player, or -1.
func _room_with_player() -> int:
	var tile := _tile_of(player.global_position)
	for room in dungeon.rooms:
		if room.rect.grow(-lock_margin_tiles).has_point(tile):
			return room.id
	return -1


# Living enemies standing in the room (floor plus its wall ring).
func _enemies_in(room_id: int) -> Array:
	var rect: Rect2i = dungeon.rooms[room_id].rect.grow(1)
	var found: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_queued_for_deletion() or e.state == Enemy.State.DEAD:
			continue
		if rect.has_point(_tile_of(e.global_position)):
			found.append(e)
	return found


func _tile_of(world_pos: Vector2) -> Vector2i:
	return Vector2i((dungeon.to_local(world_pos) / float(dungeon.tile_size)).floor())
