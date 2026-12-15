extends CanvasLayer
## AP2DS - Shown after the exit of the last level. Needs unique names: %Info (Label), %NewButton (Button).

@export var manager: LevelManager

@onready var info: Label = %Info
@onready var new_button: Button = %NewButton


func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS     # buttons keep working while the game is paused
	new_button.focus_mode = Control.FOCUS_NONE
	new_button.pressed.connect(_on_new)
	if manager == null:
		push_error("[Victory] Assign the LevelManager in the Inspector.")
		return
	manager.run_won.connect(_on_won)
	manager.level_started.connect(_on_level_started)


func _exit_tree() -> void:
	get_tree().paused = false


func _on_won(run_seed: int) -> void:
	info.text = "You cleared all %d levels!\nRun seed: %d" % [manager.total_levels, run_seed]
	visible = true
	get_tree().paused = true


func _on_level_started(_level: int, _total: int) -> void:
	visible = false                              # any new level closes the screen
	get_tree().paused = false


func _on_new() -> void:
	manager.start_new_run()
