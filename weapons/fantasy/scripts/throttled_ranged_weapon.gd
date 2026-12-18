class_name ThrottledRangedWeapon
extends RangedWeapon
## A ranged weapon for very fast automatic fire (flamethrowers, beams).
## The normal Attack Sound would play on every shot and turn into noise, so this one plays
## "Loop Sound" at most once every "Loop Sound Interval" seconds instead. Leave Attack Sound empty.

@export_group("Throttled sound")
@export var loop_sound: String = ""
@export var loop_sound_interval: float = 0.25
@export var loop_sound_volume_db: float = -8.0

var _sound_left := 0.0


func _process(delta: float) -> void:
	super(delta)
	_sound_left -= delta


func _play_loop_sound() -> void:
	if loop_sound == "" or _sound_left > 0.0:
		return
	_sound_left = loop_sound_interval
	Sfx.play(loop_sound, loop_sound_volume_db, 0.08)


func _perform_attack(direction: Vector2) -> void:
	_play_loop_sound()
	super(direction)
