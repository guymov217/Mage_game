extends Node
## -- --probe duel_bot_ladder
const Duel := preload("res://tests/duel_bot_kit.gd")


func _ready() -> void:
	var passed := true
	for i in range(2, Tuning.i("bot.levels") + 1):
		var r := await Duel.measure(self, i, i - 1)
		print("ladder %d vs %d: %s" % [i, i - 1, r])
		passed = passed and r.errors == 0 and r.wins > r.losses
	get_tree().quit(0 if passed else 1)
