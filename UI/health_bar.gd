extends CanvasLayer
## AP2DS - Health bar. Shows a Health component's value. Build and style it in the editor.
## The script only needs two nodes with unique names: %Bar (ProgressBar) and %Value (Label).

@export var health: Health                  # drag the player's Health node here
@export var smooth_time: float = 0.15       # how quickly the bar slides (0 = instant)

@onready var bar: ProgressBar = %Bar
@onready var value_label: Label = %Value

var _tween: Tween


func _ready() -> void:
	if health == null:
		push_error("[HealthBar] Assign the Health node in the Inspector.")
		return
	health.health_changed.connect(_on_health_changed)
	_refresh.call_deferred()                 # wait until Health has set its starting value


func _refresh() -> void:
	bar.max_value = health.max_health
	bar.value = health.current
	_update_label(health.current, health.max_health)


func _on_health_changed(current: float, maximum: float) -> void:
	bar.max_value = maximum
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(bar, "value", current, smooth_time)
	_update_label(current, maximum)


func _update_label(current: float, maximum: float) -> void:
	value_label.text = "%d / %d" % [ceili(current), int(maximum)]
