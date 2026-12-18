class_name Projectile
extends Area2D
## A bullet. Flies straight, damages the first thing with a Health node, vanishes on any hit.
## Collision: Layer = none, Mask = what it can hit (walls = 1, player = 2, enemies = 3).
## Optional: an AnimatedSprite2D child plays its "fly" animation (or its current one) while it travels.

@export var speed: float = 320.0
@export var lifetime: float = 1.2           # seconds before it disappears on its own

@export_group("Impact effects (optional)")
## Spawned where the projectile hits something that has Health (the target).
@export var impact_scene: PackedScene
## Spawned where it hits a wall or a prop. Empty = uses Impact Scene.
@export var wall_impact_scene: PackedScene
## Turn the effect to face the direction the projectile was travelling.
@export var rotate_impact_to_direction: bool = false
## Also play Impact Scene when the projectile just runs out of time in the air.
@export var impact_on_expire: bool = false

var direction: Vector2 = Vector2.RIGHT
var damage: float = 10.0
var shooter: Node
var _life_left: float = 0.0
var _done := false


func _ready() -> void:
	_life_left = lifetime
	body_entered.connect(_on_body_entered)
	for child in get_children():
		if child is AnimatedSprite2D:
			var fly := child as AnimatedSprite2D
			fly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if fly.sprite_frames != null and fly.sprite_frames.has_animation("fly"):
				fly.play("fly")
			else:
				fly.play()
			break


func launch(from: Vector2, dir: Vector2, dmg: float, who: Node) -> void:
	global_position = from
	direction = dir.normalized()
	rotation = direction.angle()
	damage = dmg
	shooter = who


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_life_left -= delta
	if _life_left <= 0.0 and not _done:
		_done = true
		if impact_on_expire:
			_spawn_impact(impact_scene)
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _done or body == shooter:
		return
	_done = true
	var hit_target := false
	for child in body.get_children():
		if child is Health:
			hit_target = true
			if child.take_damage(damage, shooter if is_instance_valid(shooter) else null):
				# Lets the shooter play its "hit player" sound (enemies have that slot).
				if is_instance_valid(shooter) and shooter.has_method("notify_hit"):
					shooter.notify_hit(body)
			break
	if hit_target:
		_spawn_impact(impact_scene)
	else:
		_spawn_impact(wall_impact_scene if wall_impact_scene != null else impact_scene)
	queue_free()                            # walls and targets both stop the bullet


func _spawn_impact(scene: PackedScene) -> void:
	if scene == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	fx.position = position                  # same parent as the projectile, so same coordinates
	if rotate_impact_to_direction:
		fx.rotation = direction.angle()
	get_parent().add_child.call_deferred(fx)
