class_name AttackBurst
extends BossAttack
## A ring of projectiles, repeated in waves. Each wave is turned a little, so the gaps move.

@export var projectile_scene: PackedScene       # empty = the boss's Default Projectile Scene
@export var count: int = 14                     # projectiles per ring
@export var waves: int = 3
@export var wave_delay: float = 0.45
@export_range(0.0, 90.0) var twist_degrees: float = 12.0
## Bullet damage = the boss's Attack Damage x this.
@export var damage_mult: float = 0.6
@export var speed: float = 110.0


func _init() -> void:
	attack_name = "Burst"
	windup = 0.7


func run(boss) -> void:
	if not await _telegraph(boss):
		return
	var offset := 0.0
	for w in range(waves):
		for i in range(count):
			boss.fire(projectile_scene, TAU * i / count + offset, boss.attack_damage * damage_mult, speed, i == 0)
		offset += deg_to_rad(twist_degrees)
		if not await _wait(boss, wave_delay):
			return
	boss.hold_position = false
