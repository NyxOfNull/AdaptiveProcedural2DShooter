extends CanvasLayer
## Boss health bar. Shows while a boss is fighting. Unique names: %BossName (Label), %Bar (ProgressBar).

@onready var name_label: Label = %BossName
@onready var bar: ProgressBar = %Bar


func _ready() -> void:
	layer = 6
	visible = false


func _process(delta: float) -> void:
	var boss := _find_boss()
	visible = boss != null
	if boss == null:
		return
	name_label.text = boss.boss_name
	bar.max_value = boss.health.max_health
	bar.value = lerpf(bar.value, boss.health.current, minf(1.0, delta * 10.0))


func _find_boss() -> BossEnemy:
	for b in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(b) and not b.is_queued_for_deletion() and b.engaged and b.state != Enemy.State.DEAD:
			return b as BossEnemy
	return null
