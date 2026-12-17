extends CanvasLayer
## Score and coin counter. Unique names needed: %ScoreLabel, %CoinLabel (Labels).

@export var stats: RunStats

@onready var score_label: Label = %ScoreLabel
@onready var coin_label: Label = %CoinLabel

var _last_coins := 0


func _ready() -> void:
	layer = 4
	if stats == null:
		push_error("[ScoreHud] Assign the RunStats node in the Inspector.")
		return
	stats.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	score_label.text = "Score %d" % stats.score
	coin_label.text = "Coins %d" % stats.coins
	if stats.coins > _last_coins:                  # brief flash when you pick up a coin
		coin_label.modulate = Color(1.0, 0.9, 0.4)
		create_tween().tween_property(coin_label, "modulate", Color.WHITE, 0.3)
	_last_coins = stats.coins
