class_name ChargerEnemy
extends Enemy
## Telegraphs (the usual yellow windup), then rushes in a straight line and hits what it touches.
## Set Attack Range to the distance it starts charging from (about 110-130).

@export var charge_speed: float = 230.0
@export var charge_time: float = 0.45       # charge length = speed x time
@export var hit_radius: float = 14.0

var _charge_left := 0.0
var _charge_dir := Vector2.ZERO
var _charge_hit := false


func _perform_attack(t: Node2D) -> void:
	_charge_dir = (t.global_position - global_position).normalized()
	_charge_left = charge_time
	_charge_hit = false


func _override_motion(delta: float) -> bool:
	if _charge_left <= 0.0:
		return false
	if not _charge_hit and target != null and global_position.distance_to(target.global_position) <= hit_radius:
		_charge_hit = true
		_hurt(target)
		_charge_left = 0.0                   # the charge ends on impact
		return false
	_charge_left -= delta
	# A collision after the first moment (a wall or the player) ends the charge.
	if get_slide_collision_count() > 0 and _charge_left < charge_time - 0.06:
		_charge_left = 0.0
		return false
	velocity = _charge_dir * charge_speed
	return true
