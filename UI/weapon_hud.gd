extends CanvasLayer
## AP2DS - Weapon level and XP bar. Must be a child of the Player.
## Unique names needed: %Box (any Control), %WeaponName (Label), %LevelLabel (Label), %XpBar (ProgressBar).

@onready var box: Control = %Box
@onready var name_label: Label = %WeaponName
@onready var level_label: Label = %LevelLabel
@onready var xp_bar: ProgressBar = %XpBar


func _ready() -> void:
	layer = 4
	box.visible = false
	var player := get_parent()
	if player == null or not player.has_signal("weapon_equipped"):
		push_error("[WeaponHud] Must be a child of the Player.")
		return
	player.weapon_equipped.connect(_on_weapon_equipped)


func _on_weapon_equipped(weapon: Weapon) -> void:
	if weapon == null or weapon.levels.is_empty():
		box.visible = false                  # unarmed, or a weapon that never levels
		return
	box.visible = true
	name_label.text = weapon.weapon_name
	weapon.progress_changed.connect(_on_progress)
	weapon.leveled_up.connect(_on_level_up)
	_on_progress(weapon.level, weapon.xp_in_level, weapon.xp_needed())


func _on_progress(level: int, xp_in_level: int, needed: int) -> void:
	var maxed := needed <= 0
	level_label.text = "Lv %d%s" % [level, " MAX" if maxed else ""]
	xp_bar.max_value = 1.0 if maxed else float(needed)
	xp_bar.value = xp_bar.max_value if maxed else float(xp_in_level)


func _on_level_up(_new_level: int) -> void:
	level_label.modulate = Color(0.4, 1.0, 1.0)
	create_tween().tween_property(level_label, "modulate", Color.WHITE, 0.6)
