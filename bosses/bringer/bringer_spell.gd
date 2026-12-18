class_name BringerSpell
extends Node2D
## "Death Gate": a portal opens above this spot, then a dark column crashes down on it.
## Child needed: AnimatedSprite2D named "Sprite" with an animation called "default".
## The node's origin is the ground point that gets hit. A ring on the floor warns the player.

@export var fps: float = 12.0
## Frame (from 0) where the column reaches the ground, and the last frame that can still hurt.
@export var hit_frame: int = 7
@export var last_hit_frame: int = 11
@export var radius: float = 22.0
@export var damage: float = 15.0

var shooter: Node
var _hit := false

@onready var sprite: AnimatedSprite2D = $Sprite


func setup(who: Node, dmg: float) -> void:
	shooter = who
	damage = dmg


func _ready() -> void:
	z_index = Prop.Z_BASE + int(global_position.y) + 1
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames.set_animation_speed("default", fps)
	sprite.sprite_frames.set_animation_loop("default", false)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(queue_free)
	sprite.play("default")
	queue_redraw()


func _on_frame_changed() -> void:
	queue_redraw()
	var f := sprite.frame
	if f == hit_frame:
		Sfx.play_custom(null, "", "explosion", global_position, -6.0, 0.1)
	if not _hit and f >= hit_frame and f <= last_hit_frame:
		_strike()


func _strike() -> void:
	if shooter != null and is_instance_valid(shooter) and "state" in shooter and shooter.state == Enemy.State.DEAD:
		return                                   # a dead boss's spells fizzle out
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or ("dead" in player and player.dead):
		return
	if global_position.distance_to(player.global_position) > radius:
		return
	for child in player.get_children():
		if child is Health:
			if child.take_damage(damage, shooter):
				_hit = true
				if is_instance_valid(shooter) and shooter.has_method("notify_hit"):
					shooter.notify_hit(player)
			return


# Floor warning: grows until the column lands, then disappears.
func _draw() -> void:
	if sprite == null or sprite.frame > hit_frame + 1:
		return
	var p := clampf(float(sprite.frame) / float(maxi(hit_frame, 1)), 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(0.55, 0.2, 0.9, 0.10 + 0.22 * p))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(0.8, 0.5, 1.0, 0.5 + 0.4 * p), 1.5)
