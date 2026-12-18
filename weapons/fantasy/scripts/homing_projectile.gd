class_name HomingProjectile
extends Projectile
## A bullet that bends toward the nearest enemy in front of it (magic missiles).
## Same setup as projectile.gd (Area2D, Layer none, Mask = walls + enemies).

## How fast it can turn, in degrees per second.
@export var turn_speed_degrees: float = 300.0
## It only looks for enemies this close.
@export var seek_range: float = 150.0
## Enemies behind the missile (more than this angle away from its heading) are ignored.
@export_range(10.0, 180.0) var seek_angle_degrees: float = 100.0
## Aim at this height above the enemy's feet (enemy origins are at the feet).
@export var aim_height: float = 8.0

var _target: Node2D


func _physics_process(delta: float) -> void:
	if not _done:
		_steer(delta)
	super(delta)


func _steer(delta: float) -> void:
	if not _target_ok(_target):
		_target = _find_target()
	if _target == null:
		return
	var want := (_target.global_position + Vector2(0.0, -aim_height) - global_position).angle()
	var diff := wrapf(want - direction.angle(), -PI, PI)
	var limit := deg_to_rad(turn_speed_degrees) * delta
	direction = direction.rotated(clampf(diff, -limit, limit))
	rotation = direction.angle()


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_dist := seek_range
	var cone := cos(deg_to_rad(seek_angle_degrees))
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node2D
		if not _target_ok(n):
			continue
		var to := n.global_position - global_position
		var dist := to.length()
		if dist < best_dist and direction.dot(to / maxf(dist, 0.001)) >= cone:
			best = n
			best_dist = dist
	return best


func _target_ok(n: Node2D) -> bool:
	if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
		return false
	if "state" in n and n.state == Enemy.State.DEAD:
		return false
	return global_position.distance_to(n.global_position) <= seek_range * 1.5
