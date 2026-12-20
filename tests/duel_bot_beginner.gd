extends Node
## -- --probe duel_bot_beginner
const Duel := preload("res://tests/duel_bot_kit.gd")


func _ready() -> void:
	var tier := Tuning.i("bot.default_tier")
	var r := await Duel.measure(self, tier, tier, true)
	print("tier %d vs beginner: %s" % [tier, r])
	var ok := absf(float(r.winrate) - Tuning.f("bot.beginner_winrate")) <= 0.2
	get_tree().quit(0 if ok and r.errors == 0 else 1)
