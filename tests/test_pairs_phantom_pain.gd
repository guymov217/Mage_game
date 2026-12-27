extends "res://tests/pair_robe_kit.gd"
const BATCH := ["phantom_pain"]


func test_phantom_pain_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.phantom_pain), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades then psychic")
	await forms_on_a_man(BATCH)


func test_phantom_pain_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("phantom_pain")


func test_phantom_pain_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "psychic" and c.spec.form == form, "paid " + form)


func test_phantom_pain_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.phantom_pain)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _real_hits(m: DuelMatch, victim: Fighter) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if f == victim and h.get_meta(&"pair", "") == "blades+psychic":
			hits.append({"p":p,"kind":h.kind,"sever":h.can_sever,"n":h.momentum()}))
	return hits


func test_phantom_pain_one_cut_two_legs() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var hits := _real_hits(m, f)
	var intact := {}
	for label in ["shinL","shinR"]:
		var p: VoxelPart = f.by_name[label]
		intact[p] = [p.alive_count, p.bleed, p.artery, p.fracture]
	var c := await cast_pair(m, BOOK.phantom_pain, "nova", f.torso.global_position)
	if _paid(c, "nova"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("limp")), "a witnessed real shin cut"):
			var real: VoxelPart = marks.limp
			var twin: VoxelPart = marks.phantom
			t.check(real != twin and c.opposite(f, real) == twin, "anatomically opposite shin")
			await Kit.steps(self, 12)
			t.check(hits.size() == 1 and hits[0].kind == "cut" and hits[0].p == real, "only the real wound receives a hit")
			t.eq([twin.alive_count, twin.bleed, twin.artery, twin.fracture], intact[twin], "no blood, fracture or voxels lost on the mirror")
			t.check(float(marks.get("echo_Ns",0.0)) > 0.01 and f.slow_timer > 0.0, "an actual limp on the second leg")
			var art := []
			c.paint(art)
			t.check(art.size() > 20, "hollow pink mark between the legs")
			pairs_of(m).touch("light", "blunt", twin.global_position)
			t.check(marks.has("cleared") and c.ghosts.is_empty() and not RuneTrap.claim_control(f,0.1), "light breaks the sensation but not the shared immunity")
	await Kit.close(self, m)


func test_phantom_pain_flying_arm_cut() -> void:
	var m := await duel()
	await lane(m, 6.1)
	var f := m.wizard(0).f
	var hits := _real_hits(m, f)
	var c := await rival_casts(m, BOOK.phantom_pain, "bolt", "forearmL")
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("tremor")), "a blade seen on approach catches a forearm"):
			var p: VoxelPart = marks.tremor
			var other: VoxelPart = marks.phantom
			await Kit.steps(self, 14)
			t.check(p != other and c.opposite(f, p) == other and float(marks.get("echo_Ns",0.0)) > 0.012, "the other arm receives actual pulses")
			t.check(hits.size() == 1 and hits[0].p == p and other.bleed == 0.0 and other.artery == 0.0, "no second wound")
			var h := HitEvent.new()
			h.caster_id = m.wizard(1).f.slot
			h.kind = "blunt"
			h.school = "earth"
			h.mass_kg = 1.0
			h.velocity = Vector3.LEFT * 4.1
			HitQueue.current.push(h, f, f.torso, h.momentum(), f.torso.global_position + Vector3.RIGHT * 0.08, 8711, Vector3.LEFT)
			await Kit.steps(self, 6)
			t.check(marks.has("new_hit"), "a later real hit releases the tremor")
	await Kit.close(self, m)


func test_phantom_pain_look_away() -> void:
	var m := await duel()
	await lane(m, 5.8)
	var f := m.wizard(1).f
	aim_at(m, f.torso.global_position + Vector3.RIGHT * 7.2, 1)
	await Kit.steps(self, 27)
	var c := await cast_pair(m, BOOK.phantom_pain, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("cut") and marks.has("unseen") and not marks.has("phantom"), "unseen still cuts but never echoes")
	await Kit.close(self, m)


func test_phantom_pain_stone_deflects() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.phantom_pain, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "visible crescent"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", p.pos)
		t.check(before.angle_to(p.vel) > 0.54 and p.vel.length() < before.length() * 0.48, "earth deflects and dulls a blade")
		await Kit.steps(self,HZ)
		t.check(not marks.has("paid_off") and not marks.has("phantom"), "no long-range echo")
	await Kit.close(self, m)


func test_phantom_pain_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "blades+psychic")
		t.check(offered.call(), "the rival is watching")
		foe.facing += PI
		t.check(not offered.call(), "the rival turns away")
		foe.facing -= PI
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
