class_name ImpactFx
extends Node2D
## A one-shot effect (hit spark, fireball explosion). It plays once and then deletes itself.
## Build it as: a root Node2D with this script and ONE child named "Sprite", either
##   - an AnimatedSprite2D (plays "default", or its first animation, once), or
##   - a Sprite2D with Hframes / Vframes (steps through the frames at Fps).
## Optional sound: assign a stream, or type a file name from res://audio/sfx. Both empty = silent.

@export var fps: float = 14.0
## How long a plain single-frame sprite stays before it disappears.
@export var lifetime: float = 0.5
@export var sound_stream: AudioStream
@export var sound: String = ""
@export_range(-24.0, 6.0) var sound_volume_db: float = 0.0

var _sprite: Sprite2D
var _frames := 1
var _time := 0.0


func _ready() -> void:
	z_index = Prop.Z_BASE + int(global_position.y) + 2          # in front of characters
	Sfx.play_custom(sound_stream, sound, "", global_position, sound_volume_db, 0.05)

	var animated := get_node_or_null("Sprite") as AnimatedSprite2D
	if animated != null and animated.sprite_frames != null:
		animated.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var anim_name := "default"
		if not animated.sprite_frames.has_animation(anim_name):
			var names := animated.sprite_frames.get_animation_names()
			if names.is_empty():
				_finish_later()
				set_process(false)
				return
			anim_name = names[0]
		animated.sprite_frames.set_animation_loop(anim_name, false)   # a looping effect would never end
		animated.animation_finished.connect(queue_free)
		animated.play(anim_name)
		return

	_sprite = get_node_or_null("Sprite") as Sprite2D
	if _sprite != null:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_frames = _sprite.hframes * _sprite.vframes
	if _frames > 1:
		set_process(true)
	else:
		set_process(false)
		_finish_later()


func _process(delta: float) -> void:
	_time += delta * fps
	if int(_time) >= _frames:
		queue_free()
		return
	_sprite.frame = int(_time)


func _finish_later() -> void:
	await get_tree().create_timer(lifetime).timeout
	queue_free()
