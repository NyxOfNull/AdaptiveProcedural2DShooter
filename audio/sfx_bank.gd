class_name SfxBank
extends Node
## Plays sound effects and music. Created automatically by Sfx (no Autoload needed).
## Sound files live in res://audio/sfx/<name>.wav (.ogg and .mp3 work too).

const SFX_DIR := "res://audio/sfx/"
const EXTENSIONS := [".ogg", ".wav", ".mp3"]
const POOL_SIZE := 16
const SFX_BUS := "SFX"
const MUSIC_BUS := "Music"
const SFX_VOLUME_DB := -4.0
const MUSIC_VOLUME_DB := -12.0
const HEAR_RANGE := 340.0       # positional sounds: silent beyond this many pixels from the player
const FALLOFF_DB := 18.0        # positional sounds: how much quieter they get at the edge of the range

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}
var _missing := {}
var _music: AudioStreamPlayer
var _music_name := ""


func _init() -> void:
	name = "SfxBank"
	process_mode = Node.PROCESS_MODE_ALWAYS          # keeps playing while the game is paused
	_ensure_bus(SFX_BUS)
	_ensure_bus(MUSIC_BUS)
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = MUSIC_BUS
	_music.volume_db = MUSIC_VOLUME_DB
	add_child(_music)


## Plays a file from res://audio/sfx by name.
func play(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	if sound == "":
		return
	var stream := _load(SFX_DIR + sound)
	if stream != null:
		_play_stream(stream, volume_db, pitch_variation)


## Like play(), but quieter the farther the sound is from the player.
func play_at(sound: String, world_pos: Vector2, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	if sound == "":
		return
	var stream := _load(SFX_DIR + sound)
	if stream != null:
		play_stream_at(stream, world_pos, volume_db, pitch_variation)


## Plays a stream you assigned directly in the Inspector, with distance falloff.
func play_stream_at(stream: AudioStream, world_pos: Vector2, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var adjusted := _with_falloff(world_pos, volume_db)
	if not is_nan(adjusted):
		_play_stream(stream, adjusted, pitch_variation)


## One sound slot with a fallback chain: assigned stream, else the file name, else the default name.
## A name of "none" silences the slot. A name whose file is missing also falls back to the default.
func play_custom(stream: AudioStream, sound_name: String, default_name: String, world_pos: Vector2,
		volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	if stream != null:
		play_stream_at(stream, world_pos, volume_db, pitch_variation)
		return
	var chosen := sound_name.strip_edges()
	if chosen.to_lower() == "none":
		return
	if chosen == "" or not has_sound(chosen):
		chosen = default_name
	play_at(chosen, world_pos, volume_db, pitch_variation)


func has_sound(sound: String) -> bool:
	return sound != "" and _load(SFX_DIR + sound) != null


func play_music(track: String) -> void:
	if track == _music_name and _music.playing:
		return
	var stream := _load(SFX_DIR + track)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length() * wav.mix_rate))
	elif "loop" in stream:
		stream.set("loop", true)
	_music_name = track
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	_music.stop()
	_music_name = ""


func _play_stream(stream: AudioStream, volume_db: float, pitch_variation: float) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE                  # round robin: the oldest sound is replaced
	p.stream = stream
	p.volume_db = SFX_VOLUME_DB + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


# Volume after distance falloff, or NAN when the sound is too far away to be heard.
func _with_falloff(world_pos: Vector2, volume_db: float) -> float:
	var listener := get_tree().get_first_node_in_group("player") as Node2D
	if listener == null:
		return volume_db
	var d := world_pos.distance_to(listener.global_position)
	if d > HEAR_RANGE:
		return NAN
	return volume_db - FALLOFF_DB * (d / HEAR_RANGE)


func _load(base_path: String) -> AudioStream:
	if _cache.has(base_path):
		return _cache[base_path]
	if _missing.has(base_path):
		return null
	for ext in EXTENSIONS:
		if ResourceLoader.exists(base_path + ext):
			var stream := load(base_path + ext) as AudioStream
			_cache[base_path] = stream
			return stream
	_missing[base_path] = true
	push_warning("[Sfx] No sound file found for '%s'" % base_path.get_file())
	return null


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
