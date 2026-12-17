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
	Sfx.play("victory")
	var text := "You cleared all %d levels!\n" % manager.total_levels
	var stats := get_tree().get_first_node_in_group("run_stats")
	if stats != null:
		var new_best: bool = stats.finish_run()
		text += "Score: %d%s\nCoins: %d    Kills: %d\nBest: %d\n" % [
			stats.score, "   NEW BEST!" if new_best else "", stats.coins, stats.kills, stats.high_score]
	info.text = text + "Run seed: %d" % run_seed
	visible = true
	get_tree().paused = true


func _on_level_started(_level: int, _total: int) -> void:
	visible = false                              # any new level closes the screen
	get_tree().paused = false


func _on_new() -> void:
	manager.start_new_run()
