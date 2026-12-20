extends Node
## --fixed-fps 30 --resolution 1600x900 --write-movie duel.avi -- --probe duel_vs_bot
## Two real hands. The player's camera stays current while a Scholar draws
## into that player's controller. The normal round and verdict drive the shot.

const SEED := 17
const TIER := 3


func _ready() -> void:
	var m := DuelMatch.start(self, {"seed": SEED, "bot_tier": TIER, "foe": "bot",
		"round_s": 30.0, "final_test_at_s": 20.0, "max_rounds": 2, "first_matches": true, "probe": true})
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_drive_round(m, m.round_i)
	m.phase_changed.connect(func(phase: String, i: int) -> void:
		if phase == "bow":
			_drive_round(m, i))
	await m.match_ended
	await get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


func _drive_round(m: DuelMatch, i: int) -> void:
	var player := DuelBot.drive(m.court, m.casters[0], TIER, DuelMatch.round_seed(SEED, i))
	var rival := m.bot
	var info: Dictionary = await m.round_ended
	print("duel_vs_bot seed %d, tier %d: %s" % [SEED, TIER, info])
	for b: DuelBot in [player, rival]:
		print("duel_vs_bot slot %d mana %.2f Ward %.2f: %s" % [
			b.wizard.slot, b.caster.pool.mana, DuelWard.of(b.wizard).hp, b.history])
