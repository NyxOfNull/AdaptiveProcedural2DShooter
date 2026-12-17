class_name Sfx
extends RefCounted
## Static entry point for sound: Sfx.play("coin"), Sfx.play_at("enemy_die", position), Sfx.play_music("music_dungeon").
## It creates its SfxBank node on first use, so no Autoload setup is needed.

static var _instance: SfxBank


static func play(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var bank := _bank()
	if bank == null:
		return
	if bank.is_inside_tree():
		bank.play(sound, volume_db, pitch_variation)
	else:
		bank.play.call_deferred(sound, volume_db, pitch_variation)


static func play_at(sound: String, world_pos: Vector2, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var bank := _bank()
	if bank == null:
		return
	if bank.is_inside_tree():
		bank.play_at(sound, world_pos, volume_db, pitch_variation)
	else:
		bank.play_at.call_deferred(sound, world_pos, volume_db, pitch_variation)


static func play_music(track: String) -> void:
	var bank := _bank()
	if bank == null:
		return
	if bank.is_inside_tree():
		bank.play_music(track)
	else:
		bank.play_music.call_deferred(track)


static func stop_music() -> void:
	if is_instance_valid(_instance) and _instance.is_inside_tree():
		_instance.stop_music()


static func _bank() -> SfxBank:
	if is_instance_valid(_instance):
		return _instance
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	_instance = SfxBank.new()
	tree.root.add_child.call_deferred(_instance)
	return _instance
