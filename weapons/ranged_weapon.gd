class_name RangedWeapon
extends Weapon
## Fires projectiles. Two looks:
##  - DIRECTIONAL ART: a sheet with 3 frames (side / up / down) drawn in the same cell as the body.
##  - the old rotating sprite (used when there is no "Visual" sprite, or Use Directional Art is off).

@export var projectile_scene: PackedScene
@export var projectile_count: int = 1
@export var spread_degrees: float = 3.0

@export_group("Directional art")
@export var use_directional_art: bool = true
## Tick if your SIDE frame is drawn facing LEFT. The pistol art faces right.
@export var side_art_faces_left: bool = false
## Barrel tip in IMAGE pixels inside ONE 32x32 frame (x right, y down), as an image editor shows them.
## For the up and down frames subtract the frame's start (32 or 64) from the x you read.
@export var muzzle_side: Vector2 = Vector2(30, 15)
@export var muzzle_up: Vector2 = Vector2(24, 5)
@export var muzzle_down: Vector2 = Vector2(21, 24)
## ON: shots go straight along the facing direction (Cave Story). OFF: shots go to the exact cursor.
@export var snap_shots_to_facing: bool = false
@export var recoil_pixels: float = 2.0

@export_group("Rotating sprite (old look)")
@export var hold_origin: Vector2 = Vector2(0, -6)
@export var hold_distance: float = 8.0

@onready var muzzle: Marker2D = get_node_or_null("Muzzle")

var recoil_amount := 0.0
var _base_projectile_scene: PackedScene
var _face := Vector2.DOWN
var _flipped := false


func _ready() -> void:
	_base_projectile_scene = projectile_scene
	if visual == null:
		visual = get_node_or_null("Visual") as Sprite2D


func _apply_level_data(data: WeaponLevel) -> void:
	super(data)
	projectile_count = data.projectile_count
	spread_degrees = data.spread_degrees
	projectile_scene = data.projectile_scene if data.projectile_scene != null else _base_projectile_scene


func _process(delta: float) -> void:
	super(delta)                                     # keeps the cooldown running
	if owner_player == null:
		return
	if use_directional_art and visual != null:
		_update_directional()
	else:
		_update_rotating()


# ---------------------------------------------------------------- the two looks

func _update_rotating() -> void:
	var aim: Vector2 = owner_player.aim_dir
	position = hold_origin + aim * hold_distance
	rotation = aim.angle()
	scale.y = -1.0 if aim.x < 0.0 else 1.0           # keep the gun upright when aiming left


func _update_directional() -> void:
	visible = not owner_player.dead
	position = Vector2.ZERO
	rotation = 0.0
	scale = Vector2.ONE
	_face = owner_player.get_facing_vector()
	var frame_index := 0                             # 0 = side
	_flipped = false
	z_index = 1                                      # in front of the body
	if _face.y > 0.5:
		frame_index = 2                              # down
	elif _face.y < -0.5:
		frame_index = 1                              # up: drawn behind the body
		z_index = -1
	else:
		_flipped = (_face.x > 0.0) if side_art_faces_left else (_face.x < 0.0)
	visual.frame = mini(frame_index, visual.hframes * visual.vframes - 1)
	visual.flip_h = _flipped
	# Same spot as the body sprite, so the gun lines up with the character.
	visual.position = owner_player.sprite.position - _face * recoil_amount


# Barrel tip in world coordinates, from the image pixel values in the Inspector.
func _muzzle_position() -> Vector2:
	var px := muzzle_side
	if _face.y > 0.5:
		px = muzzle_down
	elif _face.y < -0.5:
		px = muzzle_up
	var frame_size := Vector2(
		float(visual.texture.get_width()) / visual.hframes,
		float(visual.texture.get_height()) / visual.vframes)
	var local := px - frame_size * 0.5
	if _flipped:
		local.x = -local.x
	return visual.global_position + local


func _kick() -> void:
	if recoil_pixels <= 0.0:
		return
	recoil_amount = recoil_pixels
	create_tween().tween_property(self, "recoil_amount", 0.0, 0.1)


# ---------------------------------------------------------------- shooting

func _perform_attack(_direction: Vector2) -> void:
	if projectile_scene == null:
		push_error("[Weapon] %s has no Projectile Scene assigned." % weapon_name)
		return
	var directional := use_directional_art and visual != null
	var origin: Vector2
	var base_angle := aim_vector.angle()
	if directional:
		origin = _muzzle_position()
		if snap_shots_to_facing:
			base_angle = _face.angle()
		_kick()
	else:
		origin = muzzle.global_position if muzzle != null else global_position
	var parent := owner_player.get_parent()          # bullets live in the dungeon, not on the player
	for i in range(maxi(1, projectile_count)):
		var angle := base_angle + deg_to_rad(randf_range(-spread_degrees, spread_degrees))
		var bullet := projectile_scene.instantiate() as Projectile
		if bullet == null:
			push_error("[Weapon] The projectile scene's root must use projectile.gd.")
			return
		parent.add_child(bullet)
		bullet.launch(origin, Vector2.RIGHT.rotated(angle), damage, owner_player)
