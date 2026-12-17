class_name BossAttack
extends Resource
## Base class for one boss attack. Subclasses override run(). Add them to a BossPhase's Attacks list.
## "boss" is left untyped on purpose (it is a BossEnemy), which keeps these scripts independent of each other.

@export var attack_name: String = "Attack"
## Warning time before the attack starts: the boss stands still and flashes.
@export var windup: float = 0.6
@export var windup_color: Color = Color(1.0, 0.8, 0.3)


## Override this. Use `if not await _wait(boss, 0.3): return` after every wait, so a dead boss stops at once.
func run(_boss) -> void:
	pass


# Waits, then reports whether the boss is still alive and fighting.
func _wait(boss, seconds: float) -> bool:
	if not is_instance_valid(boss):
		return false
	await boss.get_tree().create_timer(seconds).timeout
	return is_instance_valid(boss) and boss.is_fighting()


# Flash + stand still for `windup` seconds.
func _telegraph(boss) -> bool:
	boss.announce(windup_color, windup)
	boss.hold_position = true
	return await _wait(boss, windup)
