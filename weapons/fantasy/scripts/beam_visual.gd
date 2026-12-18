class_name BeamVisual
extends Node2D
## The look of a continuous beam: a wide soft glow, a bright middle and a white core, plus a flare
## where it ends. Used as the "projectile scene" of a BeamWeapon level. It draws in world coordinates.

@export var core_color: Color = Color(1.0, 1.0, 0.95, 1.0)
@export var mid_color: Color = Color(1.0, 0.85, 0.35, 0.95)
@export var glow_color: Color = Color(1.0, 0.65, 0.15, 0.35)
@export var core_width: float = 1.0
@export var mid_width: float = 3.0
@export var glow_width: float = 7.0
## How much the width wobbles (0 = steady).
@export_range(0.0, 1.0) var flicker: float = 0.25
@export var end_flare_radius: float = 4.0

var _from := Vector2.ZERO
var _to := Vector2.ZERO


func _ready() -> void:
	top_level = true
	z_as_relative = false
	global_position = Vector2.ZERO
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func show_beam(from: Vector2, to: Vector2, z: int) -> void:
	_from = from
	_to = to
	z_index = z
	visible = true
	queue_redraw()


func hide_beam() -> void:
	visible = false


func _draw() -> void:
	var wob := 1.0 + randf_range(-flicker, flicker)
	draw_line(_from, _to, glow_color, glow_width * wob)
	draw_line(_from, _to, mid_color, mid_width * wob)
	draw_line(_from, _to, core_color, maxf(core_width, 1.0))
	draw_circle(_from, mid_width * 0.9 * wob, mid_color)
	draw_circle(_to, end_flare_radius * wob, glow_color)
	draw_circle(_to, end_flare_radius * 0.55 * wob, mid_color)
	draw_circle(_to, end_flare_radius * 0.25, core_color)
