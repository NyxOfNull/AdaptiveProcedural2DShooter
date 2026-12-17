class_name RoomDoor
extends StaticBody2D
## One tile of a room door. Closed = solid and visible, open = passable and hidden.
## Needs children: Sprite (Sprite2D) and CollisionShape2D.

@export var fade_time: float = 0.2

@onready var sprite: Sprite2D = $Sprite
@onready var shape: CollisionShape2D = $CollisionShape2D

var closed := false
var _tween: Tween


func _ready() -> void:
	collision_layer = 1        # the walls layer: blocks the player, enemies and bullets
	collision_mask = 0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.visible = false
	shape.disabled = true


func set_closed(value: bool) -> void:
	if value == closed:
		return
	closed = value
	shape.set_deferred("disabled", not value)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if value:
		sprite.visible = true
		sprite.modulate.a = 0.0
		_tween.tween_property(sprite, "modulate:a", 1.0, fade_time)
	else:
		_tween.tween_property(sprite, "modulate:a", 0.0, fade_time)
		_tween.tween_callback(func() -> void: sprite.visible = false)
