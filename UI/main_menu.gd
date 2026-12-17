extends Control
## AP2DS - Main menu. Needs unique names: %PlayButton, %SeedEdit (LineEdit), %QuitButton.

## Pick your dungeon scene in the Inspector.
@export_file("*.tscn") var game_scene_path: String

@onready var play_button: Button = %PlayButton
@onready var seed_edit: LineEdit = %SeedEdit
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	get_tree().paused = false
	play_button.pressed.connect(_on_play)
	quit_button.pressed.connect(get_tree().quit)
	seed_edit.text_submitted.connect(func(_text: String) -> void: _on_play())
	play_button.grab_focus()
	Sfx.play_music("music_dungeon")


func _on_play() -> void:
	Sfx.play("ui_click")
	if game_scene_path == "":
		push_error("[Menu] Set Game Scene Path in the Inspector.")
		return
	RunSettings.run_seed = _parse_seed(seed_edit.text)
	get_tree().change_scene_to_file(game_scene_path)


# Empty = random. A number is used as it is, and any other text is hashed (so "dragon" works).
func _parse_seed(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return 0
	var value: int
	if t.is_valid_int():
		value = absi(t.to_int())
	else:
		value = t.hash() & 0x7FFFFFFF
	return maxi(value, 1)
