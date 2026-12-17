class_name Enemy
extends CharacterBody2D
## Base enemy. Idles until it sees the player, then chases (path around walls) and attacks.
## Scene needs: Sprite (Sprite2D or AnimatedSprite2D), CollisionShape2D, Health.
## If Sprite is an AnimatedSprite2D, it plays idle / walk / attack / hurt / death when they exist.

signal died

enum State { IDLE, CHASE, DEAD }

const MAX_ORBS := 6

@export_group("Movement")
@export var move_speed: float = 55.0
@export var detect_range: float = 160.0     # pixels; needs a clear line of sight
@export var lose_range: float = 300.0       # gives up when the player is farther than this
@export var repath_interval: float = 0.35

@export_group("Attack timing")
## Frame of the attack animation (numbered from 0, as in the SpriteFrames panel) where the hit lands.
## -1 = ignore frames and use Attack Windup (seconds) instead.
@export var attack_hit_frame: int = -1
## Stay still until the attack animation has finished.
@export var finish_animation: bool = true
## Yellow warning flash while winding up (turn it off for animated attacks).
@export var windup_flash: bool = true

@export_group("Rewards")
@export var xp_drop: int = 3
@export var xp_orb_scene: PackedScene       # the spawner fills this in if it is empty
@export var score_value: int = 10
## What this enemy can drop besides XP (coins, hearts ...). Add DropEntry items in the Inspector.
@export var drops: Array[DropEntry] = []
## Seconds to wait after the death animation before the enemy fades away (bosses use 3).
@export var death_hold: float = 0.0

@export_group("Attack")
@export var attack_range: float = 14.0      # melee ~14; ranged enemies use ~130
@export var attack_damage: float = 10.0
@export var attack_cooldown: float = 1.0
@export var attack_windup: float = 0.25     # warning time before the hit lands

@export_group("Animation")
## Tick if your art looks LEFT in its side / plain animations. Untick if it looks right (most free assets do).
@export var art_faces_left: bool = false

@export_group("Sounds")
## Each event: assign a sound file (Stream) OR type a file name from res://audio/sfx (Sound).
## Both empty = the default sound. Type "none" in a Sound field to silence that event.
@export var sounds_enabled: bool = true
@export_subgroup("Attack")
@export var attack_stream: AudioStream
@export var attack_sound: String = ""
@export_subgroup("Shoot (projectile fired)")
@export var shoot_stream: AudioStream
@export var shoot_sound: String = ""
@export_subgroup("Hit player")
@export var hit_player_stream: AudioStream
@export var hit_player_sound: String = ""
@export_subgroup("Hurt (this enemy is hit)")
@export var hurt_stream: AudioStream
@export var hurt_sound: String = ""
@export_subgroup("Die")
@export var die_stream: AudioStream
@export var die_sound: String = ""

@onready var sprite: Node2D = $Sprite
@onready var health: Health = $Health
@onready var attack_area: Area2D = get_node_or_null("AttackArea")

var state: State = State.IDLE
var target: Node2D
var nav: Node
var anim: AnimatedSprite2D                  # null when the Sprite is a plain Sprite2D
var _path := PackedVector2Array()
var _path_index := 0
var _repath_left := 0.0
var _attack_cd := 0.0
var _winding_up := false
var _face := Vector2.DOWN
var _face_left := false
var _anim_lock := 0.0                       # while > 0, hurt / attack animations are not interrupted
var _attack_dir := Vector2.RIGHT

func _ready() -> void:
	add_to_group("enemies")
	z_index = Prop.Z_BASE + int(global_position.y)    # lower on screen = drawn in front
	if attack_area != null:
		attack_area.collision_layer = 0
		attack_area.collision_mask = 2       # only looks for the player
		attack_area.monitoring = true
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4                      # layer 3 = enemies
	collision_mask = 1 | 2                   # collides with walls (1) and the player (2)
	nav = get_tree().get_first_node_in_group("dungeon_navigation")
	anim = sprite as AnimatedSprite2D
	if anim != null:
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_play("idle")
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
	_anim_lock = maxf(0.0, _anim_lock - delta)

	target = _find_target()
	if target == null:
		state = State.IDLE
		velocity = Vector2.ZERO
		_play("idle")
		return

	var dist := global_position.distance_to(target.global_position)
	var sees := _has_line_of_sight(target)

	if state == State.IDLE:
		if sees and dist <= detect_range:
			state = State.CHASE
		else:
			_play("idle")
			return
	elif dist > lose_range:
		state = State.IDLE
		velocity = Vector2.ZERO
		_play("idle")
		return

	# CHASE
	if _override_motion(delta):
		pass                                 # a subclass (for example the charger) is moving the enemy
	elif _winding_up:
		velocity = Vector2.ZERO
	elif sees and dist <= attack_range:
		velocity = Vector2.ZERO
		_try_attack()
	else:
		velocity = _steer_toward(sees) * move_speed
	move_and_slide()
	z_index = Prop.Z_BASE + int(global_position.y)    # lower on screen = drawn in front
	_update_facing()
	_play("walk" if velocity.length() > 8.0 else "idle", false, "idle")


## Hook for subclasses: return true if you set `velocity` yourself this frame.
func _override_motion(_delta: float) -> bool:
	return false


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
	_face_toward(target)
	_orient_attack_area()
	_play("attack", true)
	_sfx(attack_stream, attack_sound, "enemy_attack")
	var delay := maxf(_attack_delay(), 0.04)   # at least one physics step, so the zone has moved
	if windup_flash:
		sprite.modulate = Color(1.0, 0.9, 0.4)
	await get_tree().create_timer(delay).timeout
	if state == State.DEAD or not is_inside_tree():
		return
	if windup_flash:
		sprite.modulate = Color.WHITE
	var t := _find_target()
	if t != null:
		_perform_attack(t)
	if finish_animation:
		var rest := _attack_anim_length() - delay
		if rest > 0.0:
			await get_tree().create_timer(rest).timeout
	_winding_up = false


# Snaps the facing to up / down / left / right (the same views the animations use)
# and turns the AttackArea to match.
func _orient_attack_area() -> void:
	if absf(_face.y) > absf(_face.x):
		_attack_dir = Vector2(0.0, signf(_face.y))
	else:
		_attack_dir = Vector2(signf(_face.x), 0.0)
	if attack_area == null:
		return
	attack_area.scale = Vector2.ONE
	attack_area.rotation = 0.0
	if _attack_dir.x < 0.0:
		attack_area.scale = Vector2(-1.0, 1.0)         # mirror: a vertical offset stays unchanged
	elif _attack_dir.y != 0.0:
		attack_area.rotation = _attack_dir.angle()     # +90 degrees = down, -90 = up

## Override in subclasses (RangedEnemy shoots, ChargerEnemy charges).
func _perform_attack(t: Node2D) -> void:
	if attack_area != null:
		for body in attack_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				_hurt(body)
				return
		return                               # nobody inside the hit zone: the attack missed
	if global_position.distance_to(t.global_position) > attack_range + 8.0:
		return                               # no AttackArea: simple distance check
	_hurt(t)

## Deals attack_damage to anything with a Health child.
func _hurt(t: Node2D) -> void:
	for child in t.get_children():
		if child is Health:
			if child.take_damage(attack_damage, self):
				notify_hit(t)
			return

# ---------------------------------------------------------------- health reactions

func _on_damaged(_amount: float, _source: Node) -> void:
	_sfx(hurt_stream, hurt_sound, "enemy_hit", -2.0, 0.1)
	if state == State.IDLE:
		state = State.CHASE                  # being shot wakes the enemy up
	sprite.modulate = Color(1.0, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if not _winding_up:
		_play("hurt", true)                  # a hit never interrupts an attack animation


func _on_died() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	died.emit()
	_sfx(die_stream, die_sound, "enemy_die")
	_drop_xp()
	_drop_loot()
	get_tree().call_group("run_stats", "add_kill", score_value)
	var wait := 0.0
	if anim != null and anim.sprite_frames != null:
		var death_name := _resolve_anim("death")
		if death_name != "":
			anim.play(death_name)
			_apply_flip(death_name)
			wait = _anim_duration(death_name)
	var tween := create_tween()
	if wait + death_hold > 0.0:
		tween.tween_interval(wait + death_hold)          # let the death animation finish before fading
	tween.tween_property(sprite, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)


# ---------------------------------------------------------------- animation

# Plays `base` (for example "walk") if the sprite has it. Tries "walk_down/_side/_up" first, then "walk".
# locked = a one-shot (attack, hurt): it is not interrupted by walk / idle for one cycle.
# fallback = animation to use when `base` does not exist.
func _play(base: String, locked := false, fallback := "") -> void:
	if anim == null or anim.sprite_frames == null:
		return
	if _anim_lock > 0.0 and not locked:
		return
	var anim_name := _resolve_anim(base)
	if anim_name == "" and fallback != "":
		anim_name = _resolve_anim(fallback)
	if anim_name == "":
		return
	if locked:
		_anim_lock = _anim_duration(anim_name)
		anim.play(anim_name)                 # restart so repeated attacks replay
	elif anim.animation != anim_name or not anim.is_playing():
		anim.play(anim_name)
	_apply_flip(anim_name)


func _resolve_anim(base: String) -> String:
	var frames := anim.sprite_frames
	var directional := "%s_%s" % [base, _facing_suffix()]
	if frames.has_animation(directional):
		return directional
	if frames.has_animation(base):
		return base
	return ""


func _facing_suffix() -> String:
	if absf(_face.y) > absf(_face.x):
		return "down" if _face.y > 0.0 else "up"
	return "side"


# Side and plain animations mirror left / right. Up and down never flip.
func _apply_flip(anim_name: String) -> void:
	if anim_name.ends_with("_up") or anim_name.ends_with("_down"):
		anim.flip_h = false
	else:
		anim.flip_h = (_face_left != art_faces_left)


# Length of one cycle in seconds.
func _anim_duration(anim_name: String) -> float:
	var frames := anim.sprite_frames
	var speed := frames.get_animation_speed(anim_name)
	if speed <= 0.0:
		return 0.3
	return float(frames.get_frame_count(anim_name)) / speed


func _update_facing() -> void:
	var dir := velocity
	if dir.length() < 5.0 and target != null:
		dir = target.global_position - global_position   # standing still: look at the player
	if dir.length() < 0.1:
		return
	_face = dir.normalized()
	if absf(_face.x) > 0.1:
		_face_left = _face.x < 0.0


func _face_toward(t: Node2D) -> void:
	if t == null:
		return
	var dir := t.global_position - global_position
	if dir.length() < 0.1:
		return
	_face = dir.normalized()
	if absf(_face.x) > 0.1:
		_face_left = _face.x < 0.0


# Seconds from the start of the attack to the hit: the hit frame's start time, or Attack Windup.
func _attack_delay() -> float:
	if attack_hit_frame >= 0 and anim != null and anim.sprite_frames != null:
		var anim_name := _resolve_anim("attack")
		if anim_name != "":
			var frames := anim.sprite_frames
			var fps := frames.get_animation_speed(anim_name) * maxf(anim.speed_scale, 0.01)
			if fps > 0.0:
				var t := 0.0
				for i in range(mini(attack_hit_frame, frames.get_frame_count(anim_name))):
					t += frames.get_frame_duration(anim_name, i)
				return t / fps
	return attack_windup


func _attack_anim_length() -> float:
	if anim == null or anim.sprite_frames == null:
		return 0.0
	var anim_name := _resolve_anim("attack")
	return _anim_duration(anim_name) if anim_name != "" else 0.0


func _drop_xp() -> void:
	if xp_orb_scene == null or xp_drop <= 0:
		return
	var count := mini(xp_drop, MAX_ORBS)
	var base := floori(float(xp_drop) / count)
	var extra := xp_drop - base * count
	for i in range(count):
		var orb := xp_orb_scene.instantiate() as XpOrb
		if orb == null:
			push_error("[Enemy] The XP orb scene's root must use xp_orb.gd.")
			return
		orb.value = base + (1 if i < extra else 0)
		orb.position = position
		get_parent().add_child.call_deferred(orb)


func _drop_loot() -> void:
	for entry in drops:
		if entry == null or entry.scene == null or randf() > entry.chance:
			continue
		var count := randi_range(mini(entry.min_count, entry.max_count), maxi(entry.min_count, entry.max_count))
		for i in range(count):
			var loot := entry.scene.instantiate() as Node2D
			loot.position = position
			get_parent().add_child.call_deferred(loot)

func wake() -> void:
	if state == State.IDLE:
		state = State.CHASE


func _sfx(stream: AudioStream, sound_name: String, default_name: String, volume_db: float = 0.0, pitch: float = 0.0) -> void:
	if sounds_enabled:
		Sfx.play_custom(stream, sound_name, default_name, global_position, volume_db, pitch)


## Called when this enemy's attack or projectile damages the target.
func notify_hit(target: Node2D) -> void:
	if sounds_enabled:
		Sfx.play_custom(hit_player_stream, hit_player_sound, "hit_player", target.global_position, -2.0)
