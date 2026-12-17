class_name LevelManager
extends Node
## AP2DS - Level progression. Owns the level number, the difficulty ramp and the exit portal.
## Must be a direct child of the dungeon generator node.

signal level_started(level: int, total: int)
signal run_won(run_seed: int)

@export_group("Bosses")
## A boss appears in the exit room on every Nth level, and always on the final level.
@export_range(1, 99) var boss_every: int = 5
## Boss scenes, used in order (the list repeats). Empty = no bosses.
@export var boss_scenes: Array[PackedScene] = []

@export_group("Run")
@export_range(1, 99) var total_levels: int = 20
## 0 = a new random run seed every run. Any other number replays the same set of dungeons.
@export var run_seed: int = 0
@export var portal_scene: PackedScene
## Leave EMPTY for a straight-line ramp. If you add one: x = progress (0..1), y = difficulty (0..1).
## A new empty Curve returns 0, so add the points (0,0) and (1,1) first.
@export var difficulty_curve: Curve

@export_group("Dungeon size")
@export_range(2, 20) var rooms_first: int = 6
@export_range(2, 20) var rooms_last: int = 11

@export_group("Enemy count per room")
@export_range(0, 6) var enemies_min_first: int = 1
@export_range(0, 6) var enemies_min_last: int = 2
@export_range(0, 8) var enemies_max_first: int = 2
@export_range(0, 8) var enemies_max_last: int = 4

@export_group("Enemy strength (multipliers)")
@export var health_mult_first: float = 1.0
@export var health_mult_last: float = 2.5
@export var damage_mult_first: float = 1.0
@export var damage_mult_last: float = 1.8
@export var speed_mult_first: float = 1.0
@export var speed_mult_last: float = 1.3

@export_group("Exit and player")
## ON = the portal stays locked until every enemy is dead.
@export var require_enemies_cleared: bool = false
## ON = health carries over to the next level. OFF = full heal every level.
@export var carry_health: bool = true
## With carry_health: fraction of max health restored when entering the next level.
@export_range(0.0, 1.0) var heal_fraction: float = 0.3

@export_group("Debug")
## N skips to the next level.
@export var debug_keys: bool = true
## The first run starts at this level (set 20 to test the hardest level quickly).
@export_range(1, 99) var debug_start_level: int = 1

var level: int = 1
var current_run_seed: int = 0
var dungeon: Node
var portal: ExitPortal
var _advancing := false


func _ready() -> void:
	add_to_group("level_manager")
	dungeon = get_parent()
	if dungeon == null or not dungeon.has_signal("dungeon_generated"):
		push_error("[Levels] Must be a direct child of the dungeon generator node.")
		return
	dungeon.dungeon_generated.connect(_on_dungeon_generated)
	_begin_run(true)       # the generator's own _ready creates level 1 right after this
	Sfx.play_music("music_dungeon")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not debug_keys or not Dev.enabled() or key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_N:
		_on_portal_entered()


func _process(_delta: float) -> void:
	if is_instance_valid(portal):
		portal.set_locked((require_enemies_cleared and enemies_alive() > 0) or boss_alive())

# ---------------------------------------------------------------- run / levels

## Starts again from level 1 with a new run seed (used by the game-over screen).
func start_new_run() -> void:
	get_tree().call_group("weapon_progress", "reset_progress")
	get_tree().call_group("run_stats", "reset")
	get_tree().paused = false
	_begin_run(false)


func _begin_run(first: bool) -> void:
	var chosen := run_seed
	if first and RunSettings.run_seed != 0:
		chosen = RunSettings.run_seed            # a seed typed in the main menu wins
	current_run_seed = chosen if chosen != 0 else _random_seed()
	level = clampi(debug_start_level, 1, total_levels) if (first and Dev.enabled()) else 1
	_apply_level_config()
	print("[Run] run seed %d, starting at level %d" % [current_run_seed, level])
	if first:
		dungeon.use_fixed_seed = true
		dungeon.fixed_seed = _level_seed()
	else:
		dungeon.generate_dungeon(_level_seed())


func _on_portal_entered() -> void:
	if _advancing:
		return
	_advancing = true
	Sfx.play("portal")
	get_tree().call_group("run_stats", "add_level_clear", level)
	if level >= total_levels:
		print("[Run] run won (run seed %d)" % current_run_seed)
		run_won.emit(current_run_seed)
		return
	_advance_level()


func _advance_level() -> void:
	var hp = _player_health()
	var before: float = hp.current if hp != null else 0.0
	level += 1
	_apply_level_config()
	print("[Run] level %d / %d" % [level, total_levels])
	dungeon.generate_dungeon(_level_seed())    # the player respawns with full health inside this call
	if carry_health and hp != null and not hp.is_dead:
		hp.current = clampf(before + hp.max_health * heal_fraction, 1.0, hp.max_health)
		hp.health_changed.emit(hp.current, hp.max_health)


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	_advancing = false
	if is_instance_valid(portal):
		portal.queue_free()
	portal = null
	var exit_id: int = dungeon.get_exit_room_id()
	if exit_id >= 0 and portal_scene != null:
		portal = portal_scene.instantiate() as ExitPortal
		if portal == null:
			push_error("[Levels] The portal scene's root must use exit_portal.gd.")
		else:
			portal.position = dungeon.get_room_center_world(exit_id)
			dungeon.add_child(portal)
			portal.entered.connect(_on_portal_entered)
	level_started.emit(level, total_levels)


# ---------------------------------------------------------------- difficulty

# 0.0 on the first level, 1.0 on the last, optionally reshaped by the curve.
func _progress() -> float:
	if total_levels <= 1:
		return 0.0
	var t := float(level - 1) / float(total_levels - 1)
	if difficulty_curve != null:
		t = clampf(difficulty_curve.sample_baked(t), 0.0, 1.0)
	return t


func _apply_level_config() -> void:
	dungeon.room_count = roundi(lerpf(rooms_first, rooms_last, _progress()))


## Used by the enemy spawner: how many enemies per room on this level.
func enemy_counts() -> Vector2i:
	var t := _progress()
	var lo := roundi(lerpf(enemies_min_first, enemies_min_last, t))
	var hi := roundi(lerpf(enemies_max_first, enemies_max_last, t))
	return Vector2i(mini(lo, hi), hi)


## Used by the enemy spawner: scales a freshly spawned enemy to this level.
func scale_enemy(enemy: Enemy) -> void:
	var t := _progress()
	enemy.attack_damage *= lerpf(damage_mult_first, damage_mult_last, t)
	enemy.move_speed *= lerpf(speed_mult_first, speed_mult_last, t)
	enemy.health.max_health *= lerpf(health_mult_first, health_mult_last, t)
	enemy.health.current = enemy.health.max_health


func enemies_alive() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion() and e.state != Enemy.State.DEAD:
			n += 1
	return n


# ---------------------------------------------------------------- helpers

func _level_seed() -> int:
	var mixed: int = current_run_seed * 73856093 + level * 19349663
	return absi(mixed) % 99999999 + 1


func _random_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi_range(1, 99999999)


func _player_health():
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "health" in player:
		return player.health
	return null


func is_boss_level() -> bool:
	if boss_scenes.is_empty():
		return false
	return level % boss_every == 0 or level == total_levels


func boss_for_level() -> PackedScene:
	if boss_scenes.is_empty():
		return null
	var index := maxi(0, ceili(float(level) / boss_every) - 1)
	return boss_scenes[index % boss_scenes.size()]


func boss_alive() -> bool:
	for b in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.state != Enemy.State.DEAD:
			return true
	return false
