class_name Pickup
extends Area2D
## An item lying on the floor. Walking over it puts it into the player's Inventory.

@export var item: ItemData
@export var icon_size: float = 14.0       # the icon is scaled so its longest side is this many pixels
@export var bob_height: float = 2.0

@onready var sprite: Sprite2D = $Sprite

var _touching: Node = null                # the player, while standing on the pickup


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2                    # detects the player (layer 2)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_item()
	_start_bobbing()
	add_to_group("pickups")


func _apply_item() -> void:
	if item == null:
		push_warning("[Pickup] This pickup has no item assigned.")
		return
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if item.icon != null:
		sprite.texture = item.icon
	if sprite.texture != null:
		var longest := maxf(sprite.texture.get_width(), sprite.texture.get_height())
		sprite.scale = Vector2.ONE * (icon_size / longest)


func _start_bobbing() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -bob_height, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", bob_height, 0.6).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node) -> void:
	_touching = body


func _on_body_exited(body: Node) -> void:
	if body == _touching:
		_touching = null


# Tries every physics frame while touched, so a full inventory that gets space picks it up.
func _physics_process(_delta: float) -> void:
	if _touching == null or item == null:
		return
	for child in _touching.get_children():
		if child is Inventory:
			if child.add_item(item):
				print("[Pickup] Picked up ", item.item_name)
				Sfx.play("pickup")
				_touching = null
				queue_free()
			return
