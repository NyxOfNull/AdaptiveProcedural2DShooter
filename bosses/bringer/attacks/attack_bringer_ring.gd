class_name AttackBringerRing
extends AttackBurst
## The existing ring-of-bullets burst, cast with the boss's "cast" animation.


func run(boss) -> void:
	boss._face_toward(boss.target)
	boss._play("cast", true)
	await super.run(boss)
