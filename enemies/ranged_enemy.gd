class_name RangedEnemy
extends Enemy
## Same brain as Enemy, but shoots a projectile instead of a melee hit.

@export var projectile_scene: PackedScene
@export var spread_degrees: float = 4.0
@export var muzzle_offset: Vector2 = Vector2(0, -6)     # body height; the enemy origin is at the feet


func _perform_attack(t: Node2D) -> void:
	if projectile_scene == null:
		push_error("[RangedEnemy] %s has no Projectile Scene assigned." % name)
		return
	var origin := global_position + muzzle_offset
	var aim := (t.global_position + muzzle_offset - origin).angle()
	aim += deg_to_rad(randf_range(-spread_degrees, spread_degrees))
	var bullet := projectile_scene.instantiate() as Projectile
	if bullet == null:
		push_error("[RangedEnemy] The projectile scene's root must use projectile.gd.")
		return
	get_parent().add_child(bullet)
	bullet.launch(origin, Vector2.RIGHT.rotated(aim), attack_damage, self)
	_sfx(shoot_stream, shoot_sound, "enemy_shoot")
