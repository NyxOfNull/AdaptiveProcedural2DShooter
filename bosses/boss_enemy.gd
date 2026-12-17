class_name BossEnemy
extends Enemy
## A boss: an Enemy that fights in phases, using attack resources.
## Scene needs the same nodes as any enemy: Sprite, CollisionShape2D, Health.
## Leave Phases empty to use a built-in three-phase fight (good for testing).

signal phase_changed(index: int)

@export var boss_name: String = "THE WARDEN"
@export var phases: Array[BossPhase] = []

@export_group("Defaults (used by attacks that have no scene of their own)")
@export var default_projectile_scene: PackedScene
@export var default_minion_scene: PackedScene

@export_group("Movement style")
## The boss keeps about this far from the player and circles around.
@export var preferred_distance: float = 90.0
## Touching the boss hurts (0 = off).
@export var contact_damage: float = 0.0
@export var contact_range: float = 20.0

@export_group("Phase changes")
@export var phase_invulnerable_seconds: float = 1.2
@export var phase_shake: float = 4.0
@export_subgroup("Phase change sound")
@export var phase_stream: AudioStream
@export var phase_sound: String = ""

var engaged := false
var hold_position := false              # attacks set this to make the boss stand still
var forcing := false                    # attacks set this to take over movement (charge)
var forced_velocity := Vector2.ZERO
var phase_index := 0

var _fight_running := false
var _last_attack: BossAttack
var _strafe := 1.0
var _strafe_left := 0.0
var _contact_cd := 0.0
var _dungeon: Node


func _ready() -> void:
	super()
	add_to_group("boss")
	_dungeon = _find_dungeon()
	if phases.is_empty():
		_build_default_phases()
	if drops.is_empty():
		_build_default_drops()
	if health != null:
		health.health_changed.connect(_on_health_changed)


# ---------------------------------------------------------------- fight flow

func is_fighting() -> bool:
	return engaged and state == State.CHASE


func current_phase() -> BossPhase:
	return phases[clampi(phase_index, 0, phases.size() - 1)]


func _start_fight() -> void:
	_fight_running = true
	engaged = true
	_sfx(phase_stream, phase_sound, "boss_roar")
	_shake(phase_shake, 0.4)
	_fight_loop()                                    # runs by itself; not awaited


func _fight_loop() -> void:
	while is_fighting():
		var phase := current_phase()
		var attack := phase.pick_attack(_last_attack)
		if attack == null:
			await get_tree().create_timer(0.5).timeout
			continue
		_last_attack = attack
		await attack.run(self)
		hold_position = false
		forcing = false
		if not is_fighting():
			break
		await get_tree().create_timer(phase.pause_after_attack).timeout
	_fight_running = false


func _on_health_changed(current: float, maximum: float) -> void:
	if state == State.DEAD or phases.is_empty():
		return
	var fraction := current / maxf(maximum, 1.0)
	var index := 0
	for i in range(phases.size()):
		if fraction <= phases[i].starts_at_health_fraction:
			index = i
	if index > phase_index:
		phase_index = index
		_enter_phase()


func _enter_phase() -> void:
	health.set_invulnerable(phase_invulnerable_seconds)
	flash(Color(1.0, 1.0, 1.0), phase_invulnerable_seconds)
	_sfx(phase_stream, phase_sound, "boss_roar")
	_shake(phase_shake, 0.5)
	phase_changed.emit(phase_index)


func _on_died() -> void:
	super()
	hold_position = true
	forcing = false
	_kill_minions()
	_shake(8.0, 0.6)


# ---------------------------------------------------------------- movement (replaces the normal chase)

func _override_motion(delta: float) -> bool:
	if not _fight_running:
		_start_fight()
	_contact_cd = maxf(0.0, _contact_cd - delta)
	if forcing:
		velocity = forced_velocity
		return true
	if hold_position or target == null:
		velocity = Vector2.ZERO
		return true
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var speed := move_speed * current_phase().speed_mult
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = randf_range(1.5, 3.0)
		_strafe = -_strafe
	if dist > preferred_distance + 24.0:
		velocity = _steer_toward(_has_line_of_sight(target)) * speed
	elif dist < preferred_distance - 24.0:
		velocity = -to_player.normalized() * speed * 0.8
	else:
		velocity = to_player.normalized().orthogonal() * _strafe * speed * 0.7
	if contact_damage > 0.0 and dist <= contact_range and _contact_cd <= 0.0:
		_contact_cd = 0.8
		damage_player(contact_damage)
	return true


# ---------------------------------------------------------------- helpers used by attacks

func announce(color: Color, seconds: float) -> void:
	_sfx(attack_stream, attack_sound, "enemy_attack")
	flash(color, seconds)


## Tints the sprite and fades it back to normal over `seconds`.
func flash(color: Color, seconds: float) -> void:
	sprite.modulate = color
	create_tween().tween_property(sprite, "modulate", Color.WHITE, maxf(seconds, 0.05))


func angle_to_player() -> float:
	return direction_to_player().angle()


func direction_to_player() -> Vector2:
	if target == null or not is_instance_valid(target):
		return Vector2.RIGHT
	return (target.global_position - global_position).normalized()


func distance_to_player() -> float:
	if target == null or not is_instance_valid(target):
		return INF
	return global_position.distance_to(target.global_position)


func damage_player(amount: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	for child in target.get_children():
		if child is Health:
			if child.take_damage(amount, self):
				notify_hit(target)
			return


## Fires one projectile at the given angle (radians) from the boss's body.
func fire(scene: PackedScene, angle: float, damage: float, bullet_speed: float = -1.0, play_sound: bool = true) -> void:
	var packed := scene if scene != null else default_projectile_scene
	if packed == null:
		push_error("[Boss] %s has no projectile scene (set Default Projectile Scene on the boss, or one on the attack)." % name)
		return
	var bullet := packed.instantiate() as Projectile
	if bullet == null:
		push_error("[Boss] The projectile scene's root must use projectile.gd.")
		return
	if bullet_speed > 0.0:
		bullet.speed = bullet_speed
	get_parent().add_child(bullet)
	bullet.launch(global_position + Vector2(0.0, -10.0), Vector2.RIGHT.rotated(angle), damage, self)
	if play_sound:
		_sfx(shoot_stream, shoot_sound, "enemy_shoot", -2.0, 0.05)


func spawn_minions(scene: PackedScene, count: int, max_alive: int) -> void:
	if scene == null:
		push_warning("[Boss] No minion scene set (Default Minion Scene or the attack's own).")
		return
	var manager := get_tree().get_first_node_in_group("level_manager")
	var alive := get_tree().get_nodes_in_group("boss_minions").size()
	for i in range(count):
		if alive >= max_alive:
			break
		var point := _free_point_near(40.0)
		if point == Vector2.INF:
			continue
		var minion := scene.instantiate() as Enemy
		if minion == null:
			push_error("[Boss] The minion scene's root must use a script extending Enemy.")
			return
		minion.position = point
		minion.add_to_group("boss_minions")
		get_parent().add_child(minion)
		if manager != null:
			manager.scale_enemy(minion)
		minion.wake()
		alive += 1


# ---------------------------------------------------------------- internals

# A spot on the floor near the boss that is not behind a wall (or Vector2.INF).
func _free_point_near(radius: float) -> Vector2:
	for attempt in range(12):
		var p := position + Vector2.from_angle(randf() * TAU) * radius
		var tile := Vector2i((_dungeon.to_local(get_parent().to_global(p)) / float(_dungeon.tile_size)).floor())
		if not _dungeon.is_walkable_tile(tile):
			continue
		var query := PhysicsRayQueryParameters2D.create(global_position, get_parent().to_global(p), 1)
		if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			return p
	return Vector2.INF


func _kill_minions() -> void:
	for m in get_tree().get_nodes_in_group("boss_minions"):
		if is_instance_valid(m) and m.health != null and not m.health.is_dead:
			m.health.current = 0.0
			m.health.is_dead = true
			m.health.health_changed.emit(0.0, m.health.max_health)
			m.health.died.emit()


func _shake(amount: float, duration: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and cam.has_method("shake"):
		cam.shake(amount, duration)


func _find_dungeon() -> Node:
	var n := get_parent()
	while n != null:
		if n.has_signal("dungeon_generated"):
			return n
		n = n.get_parent()
	return null


# A ready-to-play fight, used only when the Phases list is empty.
func _build_default_phases() -> void:
	var aimed := AttackAimed.new()
	var burst := AttackBurst.new()
	var charge := AttackCharge.new()
	var summon := AttackSummon.new()

	var p1 := BossPhase.new()
	p1.starts_at_health_fraction = 1.0
	p1.pause_after_attack = 1.3
	p1.attacks.append(aimed)
	p1.attacks.append(burst)

	var p2 := BossPhase.new()
	p2.starts_at_health_fraction = 0.66
	p2.speed_mult = 1.15
	p2.pause_after_attack = 1.0
	p2.attacks.append(aimed)
	p2.attacks.append(charge)
	if default_minion_scene != null:
		p2.attacks.append(summon)

	var burst2 := AttackBurst.new()
	burst2.count = 18
	burst2.waves = 4
	burst2.wave_delay = 0.4
	var charge2 := AttackCharge.new()
	charge2.charges = 3
	var p3 := BossPhase.new()
	p3.starts_at_health_fraction = 0.33
	p3.speed_mult = 1.3
	p3.pause_after_attack = 0.7
	p3.attacks.append(burst2)
	p3.attacks.append(charge2)
	p3.attacks.append(aimed)

	phases.append(p1)
	phases.append(p2)
	phases.append(p3)


# Generous loot, used only when the Drops list is empty.
func _build_default_drops() -> void:
	for spec in [["res://pickups/coin.tscn", 14, 20], ["res://pickups/heart.tscn", 2, 3]]:
		if not ResourceLoader.exists(spec[0]):
			continue
		var entry := DropEntry.new()
		entry.scene = load(spec[0])
		entry.chance = 1.0
		entry.min_count = spec[1]
		entry.max_count = spec[2]
		drops.append(entry)
