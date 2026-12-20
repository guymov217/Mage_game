extends RefCounted
## One round, the real controller and both inputs. Used by the gate and
## ungated 20-seed balance probes. Returns values with no scene references.

const Kit := preload("res://tests/duel_c_kit.gd")


## With reverse, A plays slot 1. Keep match and seat seeds unchanged and
## leave every result indexed by the actual slot (including winner_slot).
static func play(parent: Node, a: int, b: int, sd: int, seconds: float, beginner := false, reverse := false) -> Dictionary:
	var left_tier := b if reverse else a
	var right_tier := a if reverse else b
	var left_profile: Dictionary = Tuning.value("bot.beginner") if beginner and reverse else {}
	var m := DuelMatch.start(parent, {"seed": sd, "round_s": seconds, "headless": true, "max_rounds": 1,
		"bot_tier": right_tier, "foe": "beginner" if beginner and not reverse else "bot"})
	var left := DuelBot.drive(m.court, m.casters[0], left_tier, DuelMatch.round_seed(sd, 1), left_profile)
	var right := m.bot
	var hits := [0, 0]
	for slot in 2:
		var w := m.wizard(slot)
		w.f.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: hits[slot] += 1)
	var time_cap := seconds + Tuning.f("duel.bow_timeout_s") + 1.0
	var ended: bool = await Kit.wait_phase(parent, m, "over", int(ceil(time_cap * Engine.physics_ticks_per_second)))
	var result := m.last.duplicate(true)
	result["ended"] = ended
	result["hits"] = hits
	result["history"] = [left.history, right.history]
	result["mana"] = [left.caster.pool.mana, right.caster.pool.mana]
	result["wards"] = [DuelWard.of(left.wizard).hp, DuelWard.of(right.wizard).hp]
	print("duel %d / %d seed %d t %.2f winner %d (%s) hits %s mana %s Wards %s lost %s" %
		[left_tier, right_tier, sd, m.clock, int(result.get("winner_slot", -1)), result.get("cause", "unfinished"),
			hits, result.mana, result.wards, result.get("voxels_lost", [])])
	await Kit.close(parent, m)
	return result


static func measure(parent: Node, a: int, b: int, beginner := false) -> Dictionary:
	var tally := {"wins": 0, "losses": 0, "draws": 0, "errors": 0}
	for sd in range(1, 21):
		var r := await play(parent, a, b, sd, Tuning.f("duel.round_s"), beginner)
		if not r.ended:
			tally.errors += 1
		elif r.winner_slot == 0:
			tally.wins += 1
		elif r.winner_slot == 1:
			tally.losses += 1
		else:
			tally.draws += 1
	tally["winrate"] = float(tally.wins) / 20.0
	return tally
