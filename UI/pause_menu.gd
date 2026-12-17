extends CanvasLayer
## AP2DS - Pause menu. Esc opens and closes it.
## Needs unique names: %ResumeButton, %RestartButton, %MenuButton, %QuitButton.

## Pick your main menu scene in the Inspector.
@export_file("*.tscn") var main_menu_path: String

@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var menu_button: Button = %MenuButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	layer = 30
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS      # keep working while the game is paused
	for button in [resume_button, restart_button, menu_button, quit_button]:
		button.focus_mode = Control.FOCUS_NONE   # a focused button would steal Space (the dash key)
	resume_button.pressed.connect(func() -> void: _set_open(false))
	restart_button.pressed.connect(_on_restart)
	menu_button.pressed.connect(_on_menu)
	quit_button.pressed.connect(get_tree().quit)


func _exit_tree() -> void:
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		_set_open(false)
		get_viewport().set_input_as_handled()
	elif not get_tree().paused:                  # not while the inventory or win screen is open
		_set_open(true)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	Sfx.play("ui_click")
	visible = open
	get_tree().paused = open


func _on_restart() -> void:
	Sfx.play("ui_click")
	_set_open(false)
	var manager := get_tree().get_first_node_in_group("level_manager")
	if manager != null:
		manager.start_new_run()                  # back to level 1 with a new run seed


func _on_menu() -> void:
	Sfx.play("ui_click")
	if main_menu_path == "":
		push_error("[Pause] Set Main Menu Path in the Inspector.")
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_path)
