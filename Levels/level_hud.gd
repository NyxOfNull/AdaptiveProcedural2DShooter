extends CanvasLayer
## AP2DS - Level HUD: "Level N / 20", banners (level start, room locked / cleared) and the enemy counter.
## Nodes with unique names: %LevelLabel, %Status, %Banner (all Labels).

@export var manager: LevelManager
## Optional: the RoomLocker, so the HUD can announce locked and cleared rooms.
@export var locker: RoomLocker
@export var banner_hold: float = 0.8
@export var banner_fade: float = 0.8

@onready var level_label: Label = %LevelLabel
@onready var status: Label = %Status
@onready var banner: Label = %Banner

var _tween: Tween


func _ready() -> void:
	layer = 4
	banner.modulate.a = 0.0
	status.text = ""
	if manager == null:
		push_error("[LevelHud] Assign the LevelManager in the Inspector.")
	else:
		manager.level_started.connect(_on_level_started)
	if locker != null:
		locker.room_locked.connect(func(_id: int) -> void: _show_banner("ROOM LOCKED", Color(1.0, 0.5, 0.4)))
		locker.room_cleared.connect(func(_id: int) -> void: _show_banner("ROOM CLEARED", Color(0.4, 1.0, 0.9)))


func _on_level_started(level: int, total: int) -> void:
	level_label.text = "Level %d / %d" % [level, total]
	var text := "LEVEL %d" % level
	var color := Color.WHITE
	if manager.is_boss_level():
		text = "BOSS - LEVEL %d" % level
		color = Color(1.0, 0.45, 0.4)
	_show_banner(text, color)


func _show_banner(text: String, color: Color) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner.modulate.a = 1.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(banner_hold)
	_tween.tween_property(banner, "modulate:a", 0.0, banner_fade)


func _process(_delta: float) -> void:
	if locker != null and locker.locked_room >= 0:
		status.text = "Enemies left: %d" % locker.enemies_left
	elif manager != null and manager.require_enemies_cleared:
		var n := manager.enemies_alive()
		status.text = "Enemies left: %d" % n if n > 0 else "Exit is open"
	else:
		status.text = ""
