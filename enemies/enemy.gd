class_name Enemy
extends CharacterBody2D
## Base enemy. Idles until it sees the player, then chases (path around walls) and attacks.
## Scene needs: Sprite (any Node2D), CollisionShape2D, Health. Tune everything in the Inspector.

signal died

enum State { IDLE, CHASE, DEAD }

@export_group("Movement")
@export var move_speed: float = 55.0
@export var detect_range: float = 160.0     # pixels; needs a clear line of sight
@export var lose_range: float = 300.0       # gives up when the player is farther than this
@export var repath_interval: float = 0.35

@export_group("Attack")
@export var attack_range: float = 14.0      # melee ~14; ranged enemies use ~130
@export var attack_damage: float = 10.0
@export var attack_cooldown: float = 1.0
@export var attack_windup: float = 0.25     # warning time before the hit lands

@onready var sprite: Node2D = $Sprite
@onready var health: Health = $Health

var state: State = State.IDLE
var target: Node2D
var nav: Node
var _path := PackedVector2Array()
var _path_index := 0
var _repath_left := 0.0
var _attack_cd := 0.0
var _winding_up := false


func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4                      # layer 3 = enemies
	collision_mask = 1 | 2                   # collides with walls (1) and the player (2)
	nav = get_tree().get_first_node_in_group("dungeon_navigation")
	if health == null:
		push_error("[Enemy] %s needs a child node named Health." % name)
		return
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_repath_left -= delta

	target = _find_target()
	if target == null:
		state = State.IDLE
		velocity = Vector2.ZERO
		return

	var dist := global_position.distance_to(target.global_position)
	var sees := _has_line_of_sight(target)

	if state == State.IDLE:
		if sees and dist <= detect_range:
			state = State.CHASE
		else:
			return
	elif dist > lose_range:
		state = State.IDLE
		velocity = Vector2.ZERO
		return

	# CHASE
	if _winding_up:
		velocity = Vector2.ZERO
	elif sees and dist <= attack_range:
		velocity = Vector2.ZERO
		_try_attack()
	else:
		velocity = _steer_toward(sees) * move_speed
	move_and_slide()


# ---------------------------------------------------------------- targeting / movement

func _find_target() -> Node2D:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or ("dead" in player and player.dead):
		return null
	return player


# A ray against walls only (mask 1). Empty result = nothing in the way.
func _has_line_of_sight(t: Node2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, t.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _steer_toward(sees: bool) -> Vector2:
	var straight := (target.global_position - global_position).normalized()
	if sees or nav == null:
		return straight                      # clear view: walk straight at the player
	if _repath_left <= 0.0:                  # otherwise follow an A* path around the walls
		_repath_left = repath_interval
		_path = nav.find_path(global_position, target.global_position)
		_path_index = 0
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) < 6.0:
		_path_index += 1
	if _path_index >= _path.size():
		return straight
	return (_path[_path_index] - global_position).normalized()


# ---------------------------------------------------------------- attack

func _try_attack() -> void:
	if _attack_cd > 0.0 or _winding_up:
		return
	_winding_up = true
	_attack_cd = attack_cooldown
	sprite.modulate = Color(1.0, 0.9, 0.4)   # warning flash
	await get_tree().create_timer(attack_windup).timeout
	_winding_up = false
	if state == State.DEAD or not is_inside_tree():
		return
	sprite.modulate = Color.WHITE
	var t := _find_target()
	if t != null:
		_perform_attack(t)


## Override this in subclasses (RangedEnemy shoots instead).
func _perform_attack(t: Node2D) -> void:
	if global_position.distance_to(t.global_position) > attack_range + 8.0:
		return                               # the player stepped away during the windup
	for child in t.get_children():
		if child is Health:
			child.take_damage(attack_damage, self)
			return


# ---------------------------------------------------------------- health reactions

func _on_damaged(_amount: float, _source: Node) -> void:
	if state == State.IDLE:
		state = State.CHASE                  # being shot wakes the enemy up
	sprite.modulate = Color(1.0, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)


func _on_died() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	died.emit()
	var tween := create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)
