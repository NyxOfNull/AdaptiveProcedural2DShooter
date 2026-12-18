class_name PiercingProjectile
extends Projectile
## A bullet that keeps flying after it hits something (arrows, flames). Walls still stop it.
## Same setup as projectile.gd (Area2D, Layer none, Mask = walls + enemies), plus the options below.

## How many EXTRA targets it can pass through after the first one (0 = normal bullet).
@export var pierce_count: int = 1
## Each target it passes through takes this fraction of damage away from the next (0 = none, 0.2 = -20%).
@export_range(0.0, 0.9, 0.05) var damage_falloff: float = 0.0

@export_group("Size and fade over its lifetime")
@export var scale_start: float = 1.0
@export var scale_end: float = 1.0
@export var fade_out: bool = false

var _pierced := 0
var _hit_ids := {}


func _ready() -> void:
	super()
	scale = Vector2.ONE * scale_start


func _physics_process(delta: float) -> void:
	super(delta)
	if _done:
		return
	if scale_start != scale_end or fade_out:
		var t := 1.0 - clampf(_life_left / maxf(lifetime, 0.01), 0.0, 1.0)
		scale = Vector2.ONE * lerpf(scale_start, scale_end, t)
		if fade_out:
			modulate.a = 1.0 - t * t


func _on_body_entered(body: Node) -> void:
	if _done or body == shooter:
		return
	var id := body.get_instance_id()
	if _hit_ids.has(id):
		return
	var health: Health = null
	for child in body.get_children():
		if child is Health:
			health = child
			break
	if health == null:                                   # a wall or prop: stop here
		_done = true
		_spawn_impact(wall_impact_scene if wall_impact_scene != null else impact_scene)
		queue_free()
		return
	_hit_ids[id] = true
	var amount := damage * pow(1.0 - damage_falloff, _pierced)
	var source: Node = shooter if is_instance_valid(shooter) else null
	if health.take_damage(amount, source):
		if source != null and source.has_method("notify_hit"):
			source.notify_hit(body)
	_spawn_impact(impact_scene)
	_pierced += 1
	if _pierced > pierce_count:
		_done = true
		queue_free()
