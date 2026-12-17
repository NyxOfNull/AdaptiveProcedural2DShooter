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
const HEAR_RANGE := 340.0       # play_at: silent beyond this many pixels from the player
const FALLOFF_DB := 18.0        # play_at: how much quieter it gets at the edge of the range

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


func play(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	if sound == "":
		return
	var stream := _load(SFX_DIR + sound)
	if stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE                  # round robin: the oldest sound is replaced
	p.stream = stream
	p.volume_db = SFX_VOLUME_DB + volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


## Like play(), but quieter the farther the sound is from the player.
func play_at(sound: String, world_pos: Vector2, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var listener := get_tree().get_first_node_in_group("player") as Node2D
	if listener != null:
		var d := world_pos.distance_to(listener.global_position)
		if d > HEAR_RANGE:
			return
		volume_db -= FALLOFF_DB * (d / HEAR_RANGE)
	play(sound, volume_db, pitch_variation)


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
