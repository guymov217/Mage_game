extends Node
## A round's end (docs/DESIGN.md "מצבים", "מצבי משחק", "ידיים"; docs/tech/duel_core.md package C, RoundRules): every cause
## ends the round with the right winner and cause, through DuelMatch's real rounds (each one a rebuilt courtyard):
## - a death: decap, bisect, brain, heart, bleed (Fighter.died's causes) - the other wizard wins;
## - both hands off ("hands"), cut through at the wrists;
## - ring-out ("ring_out"): a wizard thrown below the arena's floor (a test floor with a drop: under the bedrock);
## - the time: the one who lost fewer voxels wins ("time"); exactly equal is a drawn round nobody scores ("draw", Guy 20 Dec);
## - two outs in the same physics step: a drawn round.

const Kit := preload("res://tests/duel_c_kit.gd")

var t


func _last(m: DuelMatch) -> Dictionary:
	return m.last


func _round_over(m: DuelMatch, n := 360) -> bool:
	for i in n:
		if m.phase == "over" or m.phase == "match_over":
			return true
		await get_tree().physics_frame
	return m.phase == "over" or m.phase == "match_over"


func test_every_cause_ends_the_round_with_the_right_winner() -> void:
	var m := Kit.start(self, {"rounds_to_win": 20, "max_rounds": 20, "round_s": 2.5, "final_test_at_s": 2.0})
	var r := 1
	# Deaths: [cause, the slot that dies]
	for c: Array in [["decap", 1], ["bisect", 0], ["brain", 1], ["heart", 0], ["bleed", 1]]:
		t.check(await Kit.fight(self, m), "round %d: the fight starts" % r)
		var lose := int(c[1])
		(m.wizard(lose) as Wizard).f.die(String(c[0]))
		t.check(await _round_over(m, 10), "%s: the round ends at once" % c[0])
		var info := _last(m)
		t.check(int(info.winner_slot) == 1 - lose and int(info.loser_slot) == lose and String(info.cause) == String(c[0]),
			"%s: slot %d wins, slot %d out (%s)" % [c[0], 1 - lose, lose, str(info)])
		r += 1
		t.check(await Kit.wait_round(self, m, r), "round %d is built" % r)
	# Both hands off: slot 0 loses.
	t.check(await Kit.fight(self, m), "hands: the fight starts")
	Kit.both_hands_off((m.wizard(0) as Wizard).f)
	t.check(await _round_over(m, 120), "hands: the round ends")
	t.check(int(_last(m).winner_slot) == 1 and String(_last(m).cause) == "hands", "both hands off: slot 1 wins by hands (%s)" % str(_last(m)))
	r += 1
	await Kit.wait_round(self, m, r)
	# Ring-out: slot 1 thrown under the floor (no floor below the bedrock: he falls).
	t.check(await Kit.fight(self, m), "ring-out: the fight starts")
	var fb := (m.wizard(1) as Wizard).f
	fb.teleport(Vector3(0.0, -30.0, 0.0), true)
	t.check(await _round_over(m, 240), "ring-out: the round ends")
	t.check(int(_last(m).winner_slot) == 0 and String(_last(m).cause) == "ring_out", "out of the arena: slot 0 wins by ring_out (%s)" % str(_last(m)))
	r += 1
	await Kit.wait_round(self, m, r)
	# The time: slot 1 is cut twice, slot 0 never: slot 0 wins by fewer voxels lost.
	t.check(await Kit.fight(self, m), "time: the fight starts")
	await Kit.steps(self, 20)
	var fb2 := (m.wizard(1) as Wizard).f
	Kit.cut(fb2, "L")
	await Kit.steps(self, 8)
	Kit.cut(fb2, "R")
	var score0: Array = m.score.duplicate()
	t.check(await _round_over(m, 420), "time: the round ends at round_s")
	var it := _last(m)
	print("   time: voxels lost %s, at %.2f s" % [str(it.voxels_lost), float(it.time_s)])
	t.check(String(it.cause) == "time" and int(it.winner_slot) == 0 and int((it.voxels_lost as Array)[1]) > int((it.voxels_lost as Array)[0]),
		"the time: fewer voxels lost wins (%s)" % str(it))
	t.check(absf(float(it.time_s) - m.round_s()) < 0.02, "it ends at the round's length (%.3f)" % float(it.time_s))
	t.eq(int(m.score[0]), int(score0[0]) + 1, "slot 0 scores the time's round")
	r += 1
	await Kit.wait_round(self, m, r)
	# Equal voxels at the time: a drawn round nobody scores.
	t.check(await Kit.fight(self, m), "equal: the fight starts")
	var score1: Array = m.score.duplicate()
	t.check(await _round_over(m, 420), "equal: the round ends at the time")
	t.check(String(_last(m).cause) == "draw" and int(_last(m).winner_slot) == -1, "equal voxels lost: a drawn round (%s)" % str(_last(m)))
	t.eq(m.score, score1, "nobody scores a drawn round")
	r += 1
	await Kit.wait_round(self, m, r)
	# Simultaneous: both out in one step.
	t.check(await Kit.fight(self, m), "simultaneous: the fight starts")
	var score2: Array = m.score.duplicate()
	(m.wizard(0) as Wizard).f.die("decap")
	(m.wizard(1) as Wizard).f.die("heart")
	t.check(await _round_over(m, 10), "simultaneous: the round ends")
	t.check(int(_last(m).winner_slot) == -1, "two outs in one step: a drawn round (%s)" % str(_last(m)))
	t.eq(m.score, score2, "nobody scores it")
	t.eq(m.rounds.size(), r, "one round_ended per round")
	await Kit.close(self, m)


func test_voxels_lost_counts_a_severed_part_whole() -> void:
	var m := Kit.start(self, {"round_s": 3.0})
	await Kit.fight(self, m)
	var w: Wizard = m.wizard(0)
	var rules := m.court.rules
	t.eq(rules.voxels_lost(w), 0, "nothing lost at the start")
	var fo: VoxelPart = w.f.by_name["forearmL"]
	var whole := 0
	for p: VoxelPart in w.f.parts:
		if p == fo or fo.is_ancestor_of(p) or p.parent_part == fo:
			whole += p.alive_count
	var keep := PackedInt32Array()
	for i in fo.fx.size():
		if fo.alive[i] and fo.fy[i] <= 3:
			keep.append(i)
	w.f.sever(fo, {"removed": [], "severed": []}, keep)
	await Kit.steps(self, 2)
	var lost := rules.voxels_lost(w)
	print("   a forearm off: %d voxels lost (the forearm and what hung on it held %d)" % [lost, whole])
	t.check(lost >= whole, "a severed forearm counts whole (%d >= %d)" % [lost, whole])
	await Kit.close(self, m)



func test_a_body_out_before_the_bell_beats_the_voxel_count() -> void:
	var m := Kit.start(self)
	t.check(await Kit.fight(self, m), "fight starts before the bell")
	m.wizard(1).f.die("heart")
	var verdict := m.court.rules.time_up()
	t.eq(verdict.winner, 0, "slot 0 wins")
	t.eq(verdict.cause, "heart", "the body cause stands")
	t.eq(m.rounds.size(), 1, "the pending body verdict is delivered exactly once")
	await Kit.close(self, m)


func test_only_outs_in_the_same_step_count_as_simultaneous() -> void:
	var m := Kit.start(self)
	t.check(await Kit.fight(self, m), "fight starts before the two outs")
	m.wizard(0).f.die("heart")
	await get_tree().physics_frame
	m.wizard(1).f.die("bleed")
	t.check(await _round_over(m, 10), "the round ends")
	t.eq(m.last.winner_slot, 1, "slot 1 was still standing")
	t.eq(m.last.cause, "heart", "the first cause wins")
	await Kit.close(self, m)
