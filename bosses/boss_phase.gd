class_name BossPhase
extends Resource
## One stage of a boss fight. Phases are listed from the first stage to the last.

## This phase starts when the boss is at or below this fraction of its health (1.0 = from the start).
@export_range(0.0, 1.0, 0.01) var starts_at_health_fraction: float = 1.0
## The boss moves this much faster in this phase.
@export var speed_mult: float = 1.0
## Rest between two attacks.
@export var pause_after_attack: float = 1.2
## The attacks this phase picks from (never the same one twice in a row).
@export var attacks: Array[BossAttack] = []


func pick_attack(last: BossAttack) -> BossAttack:
	if attacks.is_empty():
		return null
	if attacks.size() == 1:
		return attacks[0]
	var options: Array[BossAttack] = []
	for a in attacks:
		if a != last:
			options.append(a)
	return options[randi() % options.size()]
