class_name Prop
extends Node2D
## A decoration. The scene's origin is the prop's BASE (bottom centre, its "feet").
## Solid props use a StaticBody2D root with a small CollisionShape2D at the base; others use a Node2D root.
## Standing props sort by their y position, so the player walks in front of or behind them.

const Z_BASE := 10        # characters use Z_BASE + y too (see player.gd and enemy.gd)

## ON for standing props (pillars, tables). OFF for rugs, bones and wall decorations.
@export var sort_by_y: bool = true
## The fixed z-index used when Sort By Y is off.
@export var flat_z: int = 1
@export var anim_fps: float = 6.0

var _sprite: Sprite2D
var _frame_count := 1
var _time := 0.0


func _ready() -> void:
	_sprite = get_node_or_null("Sprite") as Sprite2D
	if _sprite != null:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_frame_count = _sprite.hframes * _sprite.vframes
	set_process(_frame_count > 1)
	z_index = (Z_BASE + int(global_position.y)) if sort_by_y else flat_z
	var me: Node = self
	var body := me as CollisionObject2D               # only solid props have a StaticBody2D root
	if body != null:
		body.collision_layer = 1      # the walls layer: blocks the player, enemies and bullets
		body.collision_mask = 0


func _process(delta: float) -> void:
	_time += delta * anim_fps
	_sprite.frame = int(_time) % _frame_count
