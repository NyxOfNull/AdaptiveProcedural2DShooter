class_name EnemyEntry
extends Resource
## One row of the spawn table: which enemy, from which level, and how common it is.

@export var scene: PackedScene
@export var min_level: int = 1
@export var weight: float = 1.0       # higher = appears more often
