class_name AttackSummon
extends BossAttack
## Calls minions (ordinary enemies) around the boss. They are killed when the boss dies.

@export var minion_scene: PackedScene           # empty = the boss's Default Minion Scene
@export var count: int = 2
@export var max_alive: int = 6                  # never more than this many minions at once


func _init() -> void:
	attack_name = "Summon"
	windup = 0.8
	windup_color = Color(0.6, 0.5, 1.0)


func run(boss) -> void:
	if not await _telegraph(boss):
		return
	boss.spawn_minions(minion_scene if minion_scene != null else boss.default_minion_scene, count, max_alive)
	if not await _wait(boss, 0.4):
		return
	boss.hold_position = false
