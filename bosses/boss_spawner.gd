extends Node2D
## AP2DS - Places the boss in the exit room on boss levels.
## Direct child of the dungeon generator node. Put it BELOW EnemySpawner and ABOVE PropSpawner.

@export var xp_orb_scene: PackedScene       # the same XP orb scene the EnemySpawner uses

var dungeon: Node


func _ready() -> void:
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[BossSpawner] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	for child in get_children():
		child.queue_free()                  # the old boss (and its minions) disappear
	var manager := get_tree().get_first_node_in_group("level_manager")
	if manager == null or not manager.is_boss_level():
		return
	var scene: PackedScene = manager.boss_for_level()
	var exit_id: int = dungeon.get_exit_room_id()
	if scene == null or exit_id < 0:
		return
	var boss := scene.instantiate() as BossEnemy
	if boss == null:
		push_error("[BossSpawner] A boss scene's root must use a script extending BossEnemy.")
		return
	var rect: Rect2i = dungeon.get_room_rect_tiles(exit_id)
	var ts := float(dungeon.tile_size)
	# Upper part of the room: the exit portal sits in the middle.
	boss.position = Vector2(rect.get_center().x + 0.5, rect.position.y + maxf(rect.size.y * 0.3, 1.5)) * ts
	if boss.xp_orb_scene == null:
		boss.xp_orb_scene = xp_orb_scene
	add_child(boss)
	manager.scale_enemy(boss)
