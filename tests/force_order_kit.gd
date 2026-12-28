extends "res://tests/winter_bind_kit.gd"


func force_bot(cubes: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "pair book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction first")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "visible opponent"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"vel": axis * 3.6, "ward": false, "down": false, "drawing": false, "airborne": true}, true)
			var pair := "telekinesis+arcane" if cubes else "arcane+telekinesis"
			t.eq(_force_choice(m, me, foe, pair), "bolt" if cubes else "", "a distant moving target, no pen")
			foe.drawing = true
			t.eq(_force_choice(m, me, foe, pair), "bolt", "a travelling shot at a distant pen")
			foe.pos = me.pos + axis * 5.1
			t.eq(_force_choice(m, me, foe, pair), "beam", "same pen, within reach")
			foe.pos = me.pos + axis * 2.5
			foe.airborne = false
			t.eq(_force_choice(m, me, foe, pair), "nova" if cubes else "burst", "counter at close quarters")
			foe.ward = true
			t.eq(_force_choice(m, me, foe, pair), "", "a Ward cancels the choice")
	await Kit.close(self, m)


func _force_choice(m: DuelMatch, me: Dictionary, foe: Dictionary, pair: String) -> String:
	for candidate: Dictionary in m.bot._pairs.reasons(me, foe):
		if candidate.pair == pair:
			t.check(not candidate.get("instant", false), "travel time counts")
			if pair == "arcane+telekinesis" and candidate.form == "bolt":
				t.check(candidate.get("arm", false), "the pen arm is the mark")
			return candidate.form
	return ""


func swallow_in_flight(id: String, school: String) -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if winter_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "a swept body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var events: Dictionary = c.told
		if id == "force_cube":
			t.check(is_equal_approx(p.mass_kg, Tuning.f("combo.tk_arcane.cube_mass")) and p.kind == "blunt" and not p.can_sever, "the block has actual mass")
		pairs_of(m).touch(school, "blunt", p.pos + UP * 3.0)
		t.check(p.in_flight(), "distant counter misses")
		pairs_of(m).touch(school, "blunt", p.pos)
		await Kit.steps(self, HZ)
		t.check(not p.in_flight() and events.has("swallowed" if school == "space" else "opened") and not events.has("paid_off") and not events.has("dropped") and not events.has("parked"), "the counter stops both stages")
	await Kit.close(self, m)
