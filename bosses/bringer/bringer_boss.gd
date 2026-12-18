class_name BringerBoss
extends BossEnemy
## The Bringer of Death. A BossEnemy with one tweak: a "hurt" animation never cuts off a
## one-shot animation that is already playing (attack / cast), so the boss keeps its
## attack readable while the player shoots it.


func _play(base: String, locked := false, fallback := "") -> void:
	if base == "hurt" and _anim_lock > 0.0:
		return
	super(base, locked, fallback)
