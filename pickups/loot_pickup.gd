class_name LootPickup
extends Node2D
## A drop lying on the floor (coin, heart ...). It drifts to the player when close.
## Needs a child Sprite2D named "Sprite". Hframes above 1 make it animate by itself.

enum Kind { COIN, HEALTH }

@export var kind: Kind = Kind.COIN
## COIN: how many coins. HEALTH: how many health points are restored.
@export var value: int = 1
@export var magnet_range: float = 56.0
@export var collect_range: float = 8.0
@export var magnet_speed: float = 150.0
@export var delay_before_magnet: float = 0.35
@export var scatter: float = 12.0
@export var bob_height: float = 2.0
@export var anim_fps: float = 8.0

@onready var sprite: Sprite2D = $Sprite

var _age := 0.0
var _speed := 0.0
var _anim_time := 0.0
var _frame_count := 1
var _scattered := false


func _ready() -> void:
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame_count = sprite.hframes * sprite.vframes
	var tween := create_tween().set_loops()
	tween.tween_property(sprite, "position:y", -bob_height, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(sprite, "position:y", bob_height, 0.5).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if _frame_count > 1:
		_anim_time += delta * anim_fps
		sprite.frame = int(_anim_time) % _frame_count


func _physics_process(delta: float) -> void:
	_age += delta
	if not _scattered:
		_scattered = true
		_scatter()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or ("dead" in player and player.dead) or not _can_collect(player):
		return
	var distance := global_position.distance_to(player.global_position)
	if distance <= collect_range and _age > 0.1:
		_collect(player)
	elif _age >= delay_before_magnet and distance <= magnet_range and _can_see(player):
		_speed = minf(_speed + 600.0 * delta, magnet_speed)
		global_position = global_position.move_toward(player.global_position, _speed * delta)


# A heart is ignored while the player is at full health (it just waits on the floor).
func _can_collect(player: Node) -> bool:
	if kind == Kind.HEALTH:
		var hp: Health = player.health
		return hp != null and hp.current < hp.max_health
	return true


func _collect(player: Node) -> void:
	match kind:
		Kind.COIN:
			Sfx.play("coin", -4.0, 0.05)
			get_tree().call_group("run_stats", "add_coins", value)
		Kind.HEALTH:
			Sfx.play("heal")
			player.health.heal(float(value))
	queue_free()


# A small random offset, but never through a wall (so nothing ends up unreachable).
func _scatter() -> void:
	var offset := Vector2.from_angle(randf() * TAU) * randf_range(0.0, scatter)
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + offset, 1)
	if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		position += offset


func _can_see(target: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
