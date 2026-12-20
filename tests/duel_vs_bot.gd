extends Node
## --fixed-fps 30 --resolution 1600x900 --write-movie duel.avi -- --probe duel_vs_bot
## Two real hands. The player's camera stays current while a Scholar draws
## into that player's controller. The normal round and verdict drive the shot.

const SEED := 17
const TIER := 3


func _ready() -> void:
	var m := DuelMatch.start(self, {"seed": SEED, "bot_tier": TIER, "foe": "bot",
		"round_s": 30.0, "final_test_at_s": 20.0, "max_rounds": 1, "first_matches": true, "probe": true})
	var player := DuelBot.drive(m.court, m.casters[0], TIER, DuelMatch.round_seed(SEED, 1))
	var rival := m.bot
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	await m.match_ended
	print("duel_vs_bot seed %d, tier %d: %s" % [SEED, TIER, m.last])
	for b: DuelBot in [player, rival]:
		print("duel_vs_bot slot %d mana %.2f Ward %.2f: %s" % [
			b.wizard.slot, b.caster.pool.mana, DuelWard.of(b.wizard).hp, b.history])
	await get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	get_tree().quit()
