class_name AttackBringerSlash
extends BossAttack
## Lunges at the player, then swings the scythe (the boss's "attack" animation).
## The blow lands on the boss's Attack Hit Frame and hits everything in a half-disc in front of it.

@export var swings: int = 1
@export var lunge_speed: float = 175.0
@export var lunge_max_time: float = 0.55
## How far in front of the boss the scythe reaches (pixels).
@export var reach: float = 85.0
@export var damage_mult: float = 1.5
@export var pause_between: float = 0.3


func _init() -> void:
	attack_name = "Reaper slash"
	windup = 0.5
	windup_color = Color(1.0, 0.4, 0.5)


func run(boss) -> void:
	for i in range(swings):
		if not await _telegraph(boss):
			return
		# --- lunge: walk (fast) toward the player until close enough
		var elapsed := 0.0
		boss.forcing = true
		while elapsed < lunge_max_time and boss.distance_to_player() > reach * 0.55:
			boss.forced_velocity = boss.direction_to_player() * lunge_speed
			await boss.get_tree().physics_frame
			if not is_instance_valid(boss) or not boss.is_fighting():
				return
			elapsed += boss.get_physics_process_delta_time()
			if elapsed > 0.1 and boss.get_slide_collision_count() > 0:
				break
		boss.forcing = false
		boss.forced_velocity = Vector2.ZERO
		boss.hold_position = true
		# --- swing
		boss._face_toward(boss.target)
		boss._play("attack", true)
		var hit_time: float = boss._attack_delay()
		if not await _wait(boss, hit_time):
			return
		_strike(boss)
		var rest: float = maxf(boss._attack_anim_length() - hit_time, 0.0) + pause_between
		if not await _wait(boss, rest):
			return
	boss.hold_position = false


func _strike(boss) -> void:
	var t: Node2D = boss.target
	if t == null or not is_instance_valid(t):
		return
	var front := -1.0 if boss._face_left else 1.0          # the art always swings toward the side it faces
	var d: Vector2 = t.global_position - boss.global_position
	if d.x * front < -10.0 or d.length() > reach or absf(d.y) > reach * 0.55:
		return
	boss.damage_player(boss.attack_damage * damage_mult)
