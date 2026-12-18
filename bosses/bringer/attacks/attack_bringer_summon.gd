class_name AttackBringerSummon
extends AttackSummon
## The existing summon attack, cast with the boss's "cast" animation.


func run(boss) -> void:
	boss._face_toward(boss.target)
	boss._play("cast", true)
	await super.run(boss)
