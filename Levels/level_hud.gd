extends CanvasLayer
## AP2DS - Level HUD: "Level N / 20", a banner at the start of each level, and the enemy counter.
## Nodes with unique names needed: %LevelLabel, %Status, %Banner (all Labels).

@export var manager: LevelManager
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
		return
	manager.level_started.connect(_on_level_started)


func _on_level_started(level: int, total: int) -> void:
	level_label.text = "Level %d / %d" % [level, total]
	banner.text = "LEVEL %d" % level
	banner.modulate.a = 1.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(banner_hold)
	_tween.tween_property(banner, "modulate:a", 0.0, banner_fade)


func _process(_delta: float) -> void:
	if manager == null:
		return
	if manager.require_enemies_cleared:
		var n := manager.enemies_alive()
		status.text = "Enemies left: %d" % n if n > 0 else "Exit is open"
	else:
		status.text = ""
