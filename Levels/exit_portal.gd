class_name ExitPortal
extends Area2D
## The level exit. Fires `entered` when the player stands in it (unless locked).

signal entered

@export var open_color: Color = Color(0.3, 0.9, 0.85)
@export var locked_color: Color = Color(0.45, 0.45, 0.5)

@onready var sprite: Sprite2D = $Sprite

var locked := false
var _fired := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2                     # detects the player (layer 2)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = open_color
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "scale", sprite.scale * 1.12, 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "scale", sprite.scale, 0.7).set_trans(Tween.TRANS_SINE)


func set_locked(value: bool) -> void:
	if value == locked:
		return
	locked = value
	sprite.modulate = locked_color if locked else open_color


# Polling (instead of body_entered) also catches a player who is already standing here when it unlocks.
func _physics_process(_delta: float) -> void:
	if locked or _fired:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_fired = true
			entered.emit()
			return
