extends CanvasLayer
## AP2DS - Game-over screen. Appears after the player's Health dies. Build and style it in the editor.
## The script only needs three nodes with unique names: %Info (Label), %RetryButton, %NewButton (Buttons).

@export var health: Health                  # drag the player's Health node here
@export var show_delay: float = 1.0         # seconds to wait so the death animation can play

@onready var info: Label = %Info
@onready var retry_button: Button = %RetryButton
@onready var new_button: Button = %NewButton

var dungeon: Node


func _ready() -> void:
	layer = 20                               # above the hotbar and the debug HUD
	visible = false
	dungeon = _find_dungeon()
	# A focused button would block player input, so buttons never take keyboard focus.
	retry_button.focus_mode = Control.FOCUS_NONE
	new_button.focus_mode = Control.FOCUS_NONE
	retry_button.pressed.connect(_on_retry)
	new_button.pressed.connect(_on_new)
	if health == null:
		push_error("[GameOver] Assign the Health node in the Inspector.")
		return
	health.died.connect(_on_died)
	if dungeon != null:
		dungeon.dungeon_generated.connect(_on_dungeon_generated)   # any new dungeon hides the screen


func _find_dungeon() -> Node:
	var n := get_parent()
	while n != null:
		if n.has_signal("dungeon_generated"):
			return n
		n = n.get_parent()
	return null


func _on_died() -> void:
	await get_tree().create_timer(show_delay).timeout
	if not health.is_dead:                   # the player already respawned (for example with R)
		return
	var text := ""
	var stats := get_tree().get_first_node_in_group("run_stats")
	if stats != null:
		var new_best: bool = stats.finish_run()
		text += "Score: %d%s\nCoins: %d    Kills: %d\nBest: %d\n" % [
			stats.score, "   NEW BEST!" if new_best else "", stats.coins, stats.kills, stats.high_score]
	if dungeon != null:
		text += "Seed: %d" % dungeon.current_seed
	info.text = text
	Sfx.play("game_over")
	visible = true


func _on_dungeon_generated(_ok: bool, _seed: int) -> void:
	visible = false


func _on_retry() -> void:
	if dungeon != null:
		dungeon.generate_dungeon(dungeon.current_seed)   # same layout, same enemies, same pickups


func _on_new() -> void:
	var manager := get_tree().get_first_node_in_group("level_manager")
	if manager != null:
		manager.start_new_run()                  # back to level 1 with a new run seed
	elif dungeon != null:
		dungeon.generate_new_random_dungeon()
