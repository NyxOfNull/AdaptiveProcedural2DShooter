class_name AttackAimed
extends BossAttack
## A quick volley of shots aimed at the player (re-aimed for every shot).

@export var projectile_scene: PackedScene
@export var shots: int = 5
@export var interval: float = 0.18
@export_range(0.0, 45.0) var spread_degrees: float = 5.0
@export var damage_mult: float = 0.8
@export var speed: float = 170.0


func _init() -> void:
	attack_name = "Aimed volley"
	windup = 0.5


func run(boss) -> void:
	if not await _telegraph(boss):
		return
	for i in range(shots):
		var angle: float = boss.angle_to_player() + deg_to_rad(randf_range(-spread_degrees, spread_degrees))
		boss.fire(projectile_scene, angle, boss.attack_damage * damage_mult, speed, true)
		if not await _wait(boss, interval):
			return
	boss.hold_position = false
