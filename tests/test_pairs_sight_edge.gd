extends "res://tests/pair_robe_kit.gd"
const Ray := preload("res://scripts/duel/pairs/sight_edge.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const BATCH := ["sight_edge"]


func test_sight_edge_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.sight_edge), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "psychic then blades")
	await forms_on_a_man(BATCH)


func test_sight_edge_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("sight_edge")


func test_sight_edge_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "psychic" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func test_sight_edge_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.sight_edge)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _hits(m: DuelMatch, victim: Fighter) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == f and h.get_meta(&"pair", "") == "psychic+blades":
			hits.append({"p":p, "j":h.momentum(), "kind":h.kind, "school":h.school, "sever":h.can_sever,
				"safe":h.get_meta(&"bone_safe",false), "depth":h.get_meta(&"depth_k",1.0), "edge":SpellHits.edge_of(h)}))
	return hits


func test_sight_edge_tracks_the_first_limb() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var eye := Sight.point(f)
	var arm: VoxelPart = f.by_name["forearmR"]
	var high := Ray.first_on_line(f, f.head, eye, eye.lerp(arm.global_position, 1.17), 0.0)
	t.check(high.p != f.head and high.n > 0.0 and high.n <= eye.distance_to(arm.global_position), "a real segment crossing the raised arm meets the first body part")
	var empty := Ray.first_on_line(f, f.head, eye, eye + Vector3.UP * 2.1, 0.0)
	t.eq(empty.p, f.head, "no arm on this line means a brow cut")
	t.check(empty.n == 0.0, "no nearest-hand shortcut")
	await Kit.close(self, m)


func test_sight_edge_only_a_shallow_second_contact() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var hits := _hits(m, f)
	var c := await cast_pair(m, BOOK.sight_edge, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var limit: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("thread")), "the lens arrived before its edge"):
			var art := []
			c.paint(art)
			t.check(art.size() > 40, "an actual filament on the contact line")
			if t.check(await until(HZ, func(): return hits.size() >= 2), "lens plus one cut"):
				t.check(hits[0].school == "psychic" and hits[0].p == f.head, "brow receives the lens")
				var cut: Dictionary = hits[1]
				t.check(cut.school == "blades" and cut.kind == "cut" and cut.p == marks.sight_cut, "the traced part receives the edge")
				t.check(not cut.sever and cut.safe and cut.depth < 0.18 and cut.edge.length() > 0.08, "no stage, sever or deep cut")
				t.check(hits[0].j + cut.j <= limit + 0.01, "both contacts inside one allowance")
				await Kit.steps(self, HZ / 2)
				t.eq(hits.size(), 2, "no extra hidden blow")
	await Kit.close(self, m)


func test_sight_edge_blunted_during_the_warning() -> void:
	var m := await duel()
	await lane(m, 6.4)
	var f := m.wizard(1).f
	var hits := _hits(m, f)
	var c := await cast_pair(m, BOOK.sight_edge, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("thread")), "line on screen"):
			var mid: Vector3 = marks.thread.eye.lerp(marks.thread.to, 0.5)
			pairs_of(m).touch("earth", "blunt", mid)
			await Kit.steps(self, HZ / 2)
			t.check(marks.has("dull") and not marks.has("sight_cut") and hits.size() == 1, "earth leaves the lens and disarms the edge")
	await Kit.close(self, m)


func test_sight_edge_dark_and_averted() -> void:
	for light in [true, false]:
		var m := await duel()
		await lane(m, 7.4)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.sight_edge, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if light:
				pairs_of(m).touch("light", "blunt", c.thrown[0].pos)
			else:
				aim_at(m, f.torso.global_position + Vector3.RIGHT * 9.0, 1)
			await Kit.steps(self, HZ)
			t.check(marks.has("deflected" if light else "passed") and not marks.has("brow") and not marks.has("sight_cut"), "light or turning aside prevents both impacts")
		await Kit.close(self, m)


func test_sight_edge_beam_cannot_stack() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var hits := _hits(m, f)
	var c := await cast_pair(m, BOOK.sight_edge, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		for i in HZ:
			aim_at(m, f.torso.global_position)
			await get_tree().physics_frame
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.eq(marks.get("cuts", 0), 1, "one living cut during a long beam")
		t.eq(hits.filter(func(row): return row.kind == "cut").size(), 1, "verified in the real hit queue")
	await Kit.close(self, m)


func test_sight_edge_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "psychic+blades")
		t.check(offered.call(), "the rival is watching")
		foe.facing += PI
		t.check(not offered.call(), "the rival turns away")
		foe.facing -= PI
		foe.ward = true
		foe.drawing = true
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
