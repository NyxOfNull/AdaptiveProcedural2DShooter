class_name BeamWeapon
extends ThrottledRangedWeapon
## A continuous laser. Hold the attack button: while it is held the beam is on and it hurts every
## enemy along it (it stops at walls). Set Automatic ON and a short Cooldown - that is the damage tick,
## and Damage is the damage per tick. Each level's "Projectile Scene" must be a BeamVisual scene.
## The beam follows the cursor, starts at the gun's barrel and lingers a moment after the last tick.

## Beam length per level, level 1 first. The last value is used for any higher level.
@export var level_ranges: PackedFloat32Array = PackedFloat32Array([120.0, 150.0, 190.0])
@export var beam_range: float = 120.0
## ON: the beam passes through enemies. OFF: it stops at the first one.
@export var pierce_enemies: bool = true
## Thickness of the damaging part of the beam (pixels).
@export var hit_width: float = 14.0
@export var linger: float = 0.1

var _beam: BeamVisual
var _beam_left := 0.0


func _apply_level_data(data: WeaponLevel) -> void:
	super(data)
	if not level_ranges.is_empty():
		beam_range = level_ranges[mini(level - 1, level_ranges.size() - 1)]
	if _beam != null:                          # a new level may use a different beam look
		_beam.queue_free()
		_beam = null


func _perform_attack(_direction: Vector2) -> void:
	if projectile_scene == null:
		push_error("[BeamWeapon] %s has no Projectile Scene (a BeamVisual scene) assigned." % weapon_name)
		return
	_play_loop_sound()
	_beam_left = linger
	var result := _trace(_beam_origin(), _beam_dir())
	for h in result.hits:
		(h as Health).take_damage(damage, owner_player)


func _process(delta: float) -> void:
	super(delta)
	if owner_player == null:
		return
	if _beam_left > 0.0 and not owner_player.dead:
		_beam_left -= delta
		if _beam == null:
			_beam = projectile_scene.instantiate() as BeamVisual
			if _beam == null:
				push_error("[BeamWeapon] The projectile scene's root must use beam_visual.gd.")
				return
			add_child(_beam)
		var start := _beam_origin()
		var result := _trace(start, _beam_dir())
		_beam.show_beam(start, result.end, Prop.Z_BASE + int(owner_player.global_position.y) + 2)
	elif _beam != null:
		_beam.hide_beam()


func _beam_origin() -> Vector2:
	if use_directional_art and visual != null:
		return _muzzle_position()
	return muzzle.global_position if muzzle != null else global_position


func _beam_dir() -> Vector2:
	return owner_player.aim_dir.normalized() if owner_player.aim_dir != Vector2.ZERO else Vector2.RIGHT


## Sweeps the beam. Returns { "end": Vector2, "hits": Array of Health }.
## A wall stops it (a ray); enemies are found with a thin box along the beam, so a beam that leaves the
## barrel a little above an enemy's feet still hits it.
func _trace(start: Vector2, dir: Vector2) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var end := start + dir * beam_range
	var hits: Array = []
	var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(start, end, 1))
	if not wall.is_empty():
		end = wall.position
		var wall_health := _find_health(wall.collider as Node)      # a breakable prop is hurt, then stops the beam
		if wall_health != null:
			hits.append(wall_health)
	var length := start.distance_to(end)
	if length > 1.0:
		var box := RectangleShape2D.new()
		box.size = Vector2(length, hit_width)
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = box
		query.transform = Transform2D(dir.angle(), start + dir * (length * 0.5))
		query.collision_mask = 4                                      # enemies (layer 3)
		var found: Array[Dictionary] = []
		for r in space.intersect_shape(query, 32):
			var health := _find_health(r.collider as Node)
			if health != null:
				var along := (r.collider as Node2D).global_position.distance_to(start)
				found.append({"health": health, "along": along})
		found.sort_custom(func(a, b): return a.along < b.along)
		for entry in found:
			hits.append(entry.health)
			if not pierce_enemies:
				end = start + dir * minf(entry.along, length)
				break
	return {"end": end, "hits": hits}
