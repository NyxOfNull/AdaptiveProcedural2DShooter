class_name DropEntry
extends Resource
## One possible drop. Put several in an enemy's "Drops" list.

@export var scene: PackedScene
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
@export var min_count: int = 1
@export var max_count: int = 1
