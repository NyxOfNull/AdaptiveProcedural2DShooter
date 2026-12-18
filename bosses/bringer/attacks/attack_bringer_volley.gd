class_name AttackBringerVolley
extends AttackAimed
## The existing aimed volley, cast with the boss's "cast" animation.


func run(boss) -> void:
	boss._face_toward(boss.target)
	boss._play("cast", true)
	await super.run(boss)
