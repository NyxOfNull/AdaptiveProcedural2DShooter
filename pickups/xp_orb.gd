class_name XpOrb
extends Node2D
## A drop of XP. Drifts to the player when close and gives its value to the equipped weapon.

@export var value: int = 1
@export var magnet_range: float = 64.0
@export var collect_range: float = 8.0
@export var magnet_speed: float = 170.0
@export var delay_before_magnet: float = 0.4
@export var scatter: float = 14.0           # random offset from where the enemy died

@onready var sprite: Sprite2D = $Sprite

var _age := 0.0
var _speed := 0.0


func _ready() -> void:
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position += Vector2.from_angle(randf() * TAU) * randf_range(0.0, scatter)   # purely visual randomness
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -2.0, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", 2.0, 0.5).set_trans(Tween.TRANS_SINE)


func _physics_process(delta: float) -> void:
	_age += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or ("dead" in player and player.dead):
		return
	var distance := global_position.distance_to(player.global_position)
	if distance <= collect_range and _age > 0.1:
		player.add_xp(value)
		Sfx.play("xp", -8.0, 0.1)
		queue_free()
	elif _age >= delay_before_magnet and distance <= magnet_range and _can_see(player):
		_speed = minf(_speed + 600.0 * delta, magnet_speed)
		global_position = global_position.move_toward(player.global_position, _speed * delta)


# Not through walls: a ray against the wall layer (mask 1).
func _can_see(target: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
