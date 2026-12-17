class_name Weapon
extends Node2D
## Base class for every weapon. A weapon is its own scene, placed under the player's WeaponHolder.

signal attack_started
signal leveled_up(new_level: int)
signal progress_changed(level: int, xp_in_level: int, xp_needed: int)   # xp_needed 0 = max level

@export var weapon_name: String = "Weapon"
@export var icon: Texture2D
@export var damage: float = 10.0
@export var cooldown: float = 0.4
## The player plays attack_<animation_name>_down / _side / _up. Leave EMPTY for no attack animation.
@export var animation_name: String = "sword"
@export var attack_duration: float = 0.35
@export var attack_sound: String = ""

@export_group("Aiming")
@export var faces_cursor: bool = false
@export var automatic: bool = false

@export_group("Levels")
## Leave EMPTY for a weapon that never levels. Otherwise: one entry per level, level 1 first.
@export var levels: Array[WeaponLevel] = []
## Optional: the Sprite2D that shows this weapon (a level can change its texture).
@export var visual: Sprite2D

var owner_player: Node
var aim_vector: Vector2 = Vector2.RIGHT
var level: int = 1
var xp: int = 0
var xp_in_level: int = 0
var _cooldown_left: float = 0.0


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left -= delta


func can_attack() -> bool:
	return _cooldown_left <= 0.0


func try_attack(direction: Vector2, aim: Vector2 = Vector2.ZERO) -> bool:
	if not can_attack():
		return false
	_cooldown_left = cooldown
	aim_vector = aim.normalized() if aim != Vector2.ZERO else direction
	attack_started.emit()
	Sfx.play(attack_sound, -2.0, 0.06)
	_perform_attack(direction)
	return true


func _perform_attack(_direction: Vector2) -> void:
	pass


func _find_health(node: Node) -> Health:
	for child in node.get_children():
		if child is Health:
			return child
	return null


# ---------------------------------------------------------------- levels

## Sets total XP, works out the level, applies its stats. announce = emit leveled_up on a level gain.
func set_xp(total: int, announce: bool = false) -> void:
	xp = maxi(0, total)
	var old_level := level
	level = 1
	xp_in_level = xp
	while level < levels.size() and xp_in_level >= levels[level - 1].xp_to_next:
		xp_in_level -= levels[level - 1].xp_to_next
		level += 1
	if not levels.is_empty():
		_apply_level_data(levels[level - 1])
	progress_changed.emit(level, xp_in_level, xp_needed())
	if announce and level > old_level:
		leveled_up.emit(level)


func xp_needed() -> int:
	if level >= levels.size():
		return 0
	return levels[level - 1].xp_to_next


func max_xp() -> int:
	var total := 0
	for i in range(levels.size() - 1):
		total += levels[i].xp_to_next
	return total


## Subclasses extend this (call super first).
func _apply_level_data(data: WeaponLevel) -> void:
	damage = data.damage
	cooldown = data.cooldown
	if visual != null and data.weapon_texture != null:
		visual.texture = data.weapon_texture
