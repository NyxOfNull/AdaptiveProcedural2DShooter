class_name RunStats
extends Node
## Score, coins and kills for the current run, plus the saved high score.
## Must be a direct child of the dungeon generator node.

signal changed

const SAVE_PATH := "user://highscore.cfg"

@export var score_per_coin: int = 5
## Awarded when you take the exit, multiplied by the level number.
@export var level_clear_bonus: int = 100

var coins := 0
var score := 0
var kills := 0
var high_score := 0


func _ready() -> void:
	add_to_group("run_stats")
	high_score = _load_high_score()


func reset() -> void:
	coins = 0
	score = 0
	kills = 0
	changed.emit()


func add_kill(points: int) -> void:
	kills += 1
	score += points
	changed.emit()


func add_coins(amount: int) -> void:
	coins += amount
	score += amount * score_per_coin
	changed.emit()


func add_level_clear(level: int) -> void:
	score += level_clear_bonus * level
	changed.emit()


## Call when a run ends. Returns true if this is a new high score.
func finish_run() -> bool:
	var is_new := score > high_score
	if is_new:
		high_score = score
		var cfg := ConfigFile.new()
		cfg.set_value("scores", "best", high_score)
		cfg.save(SAVE_PATH)
	return is_new


func _load_high_score() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("scores", "best", 0))
