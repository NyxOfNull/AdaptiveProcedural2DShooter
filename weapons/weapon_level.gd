class_name WeaponLevel
extends Resource
## One level of a weapon. Add them to a weapon scene's "Levels" list (first entry = level 1).

@export var xp_to_next: int = 10          # XP needed to reach the next level (ignored on the last level)
@export var damage: float = 10.0
@export var cooldown: float = 0.4

@export_group("Ranged weapons")
@export var projectile_count: int = 1
@export var spread_degrees: float = 3.0
## The bullet for this level (its look, size and speed live in that scene). Empty = the weapon's own bullet.
@export var projectile_scene: PackedScene

@export_group("Melee weapons")
@export var reach: float = 16.0
@export var hitbox_scale: Vector2 = Vector2.ONE

@export_group("Visual")
## Optional: replaces the texture of the weapon's Visual sprite at this level.
@export var weapon_texture: Texture2D
