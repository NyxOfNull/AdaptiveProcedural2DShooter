class_name AttackBringerSpell
extends BossAttack
## Raises an arm (the "cast" animation) and opens Death Gates (bringer_spell.tscn) on the player.
## The first gate lands exactly on the player; extra ones land around it.

@export var spell_scene: PackedScene
@export var count: int = 1
@export var interval: float = 0.35
## Extra gates land up to this far (pixels) from the player.
@export var scatter: float = 38.0
@export var damage_mult: float = 1.2


func _init() -> void:
	attack_name = "Death Gate"
	windup = 0.6
	windup_color = Color(0.7, 0.4, 1.0)


func run(boss) -> void:
	if spell_scene == null:
		push_warning("[AttackBringerSpell] No Spell Scene assigned.")
		return
	boss._face_toward(boss.target)
	boss._play("cast", true)
	if not await _telegraph(boss):
		return
	for i in range(count):
		var t: Node2D = boss.target
		if t == null or not is_instance_valid(t):
			break
		var pos := t.global_position
		if i > 0:
			pos += Vector2.from_angle(randf() * TAU) * randf_range(scatter * 0.4, scatter)
		var fx := spell_scene.instantiate() as BringerSpell
		if fx == null:
			push_error("[AttackBringerSpell] The spell scene's root must use bringer_spell.gd.")
			return
		boss.get_parent().add_child(fx)
		fx.global_position = pos
		fx.setup(boss, boss.attack_damage * damage_mult)
		if not await _wait(boss, interval):
			return
	if not await _wait(boss, 0.6):
		return
	boss.hold_position = false
