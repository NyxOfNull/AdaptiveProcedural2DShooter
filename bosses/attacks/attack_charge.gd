class_name AttackCharge
extends BossAttack
## Warns, then rushes in a straight line toward where the player was. Stops at a wall.

@export var charges: int = 2
@export var charge_speed: float = 240.0
@export var charge_time: float = 0.55
@export var hit_radius: float = 22.0
@export var damage_mult: float = 1.4
@export var pause_between: float = 0.4


func _init() -> void:
	attack_name = "Charge"
	windup = 0.7
	windup_color = Color(1.0, 0.4, 0.3)


func run(boss) -> void:
	for i in range(charges):
		if not await _telegraph(boss):
			return
		var dir: Vector2 = boss.direction_to_player()
		var elapsed := 0.0
		var hit := false
		boss.forcing = true
		while elapsed < charge_time:
			boss.forced_velocity = dir * charge_speed
			await boss.get_tree().physics_frame
			if not is_instance_valid(boss) or not boss.is_fighting():
				return
			elapsed += boss.get_physics_process_delta_time()
			if not hit and boss.distance_to_player() <= hit_radius:
				hit = true
				boss.damage_player(boss.attack_damage * damage_mult)
			if elapsed > 0.1 and boss.get_slide_collision_count() > 0:
				break                                    # hit a wall or a prop
		boss.forcing = false
		boss.forced_velocity = Vector2.ZERO
		if not await _wait(boss, pause_between):
			return
	boss.hold_position = false
