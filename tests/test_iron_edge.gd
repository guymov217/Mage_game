extends "res://tests/pair_robe_kit.gd"
const BATCH := ["iron_edge"]


func test_iron_edge_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.iron_edge), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+metal")
	await forms_on_a_man(BATCH)


func test_iron_edge_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("iron_edge")


func test_iron_edge_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "metal" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "blades+metal":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_iron_edge_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.iron_edge)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_iron_edge_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "blades+metal")
		t.check(offered.call(), "the rival is drawing")
		foe.drawing = false
		t.check(not offered.call(), "no casting arm to catch")
		foe.drawing = true
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_iron_edge_pulls_a_real_unarmoured_cut_toward_iron() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var box := BoxShape3D.new()
	box.size = Vector3(1.91, 2.43, 0.28)
	Breakable.make(m.court, "ac_column", "iron", foot_of(f) + Vector3.BACK * 1.27, 0.0,
		box, UP * 1.215, [], {}, false, 2.0)
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.iron_edge, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("tug")), "a gritted body can feel the grate"):
			var g: Dictionary = c.flecks.front()
			var p: VoxelPart = g.link.part
			t.check(g.goal.z > g.at.z + 0.2, "the force goes across the line of fire")
			t.check(p == marks.grit and not hits.is_empty(), "a surviving cut made the limb magnetic")
			if not hits.is_empty():
				var index := clampi(int(c.spec.size_class) + 1, 0, 2)
				t.check(hits[0].kind == "cut" and is_equal_approx(float(hits[0].depth), float(c.cfg.depth[index])), "a step deeper with the same maximum")
			await Kit.steps(self, HZ / 7)
			var sites := []
			c.iron_sites(sites, null)
			t.check(sites.size() == 1 and sites[0].f == f and float(marks.get("grit_Ns", 0.0)) > 0.04, "it exposes the struck limb to other magnets and pulls")
			var art := []
			c.paint(art)
			t.check(art.size() > 17, "visible filings at the wound")
			pairs_of(m).touch("lightning", "burn", g.at)
			sites.clear()
			c.iron_sites(sites, null)
			t.check(c.flecks.is_empty() and marks.has("scrambled") and sites.is_empty(), "lightning clears even the target marker")
	await Kit.close(self, m)


func test_iron_edge_two_paid_drawings_a_magnetic_curtain_steals_the_rival_blade() -> void:
	var m := await duel()
	await lane(m, 7.4)
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(m.wizard(1).f)
	var gate := await cast_pair(m, BOOK.iron_edge, "wall", a.lerp(b, 0.5))
	if _paid(gate, "wall") and t.check(not gate.posts.is_empty(), "a real curtain across the lane"):
		var art := []
		gate.paint(art)
		t.check(art.size() > 220, "forked steel links and a visible field")
		var c := await rival_casts(m, BOOK.iron_edge)
		if _paid(c) and t.check(c.source == m.wizard(1).f, "other seat sends it back"):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("caught_iron")), "the opponent's iron spine is intercepted in flight")
			await Kit.steps(self, HZ / 2)
			t.check(not marks.has("cut") and not marks.has("grit"), "the dead edge does not deal a second hit")
	await Kit.close(self, m)


func test_iron_edge_earth_deflects_the_real_crescent() -> void:
	var m := await duel()
	await lane(m, 7.8)
	var c := await cast_pair(m, BOOK.iron_edge, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "launched"):
		var blade: SolidPieces.Piece = c.thrown.front()
		var before := blade.vel
		var marks: Dictionary = c.told
		t.check(blade.has_meta(&"iron_edge") and blade.school == "blades", "the metal edge is still a blade")
		pairs_of(m).touch("earth", "blunt", blade.pos)
		t.check(marks.has("blunted") and before.angle_to(blade.vel) > 0.47 and blade.vel.length() < before.length() * 0.5, "earth turns it aside")
		await Kit.steps(self, HZ)
		t.check(not marks.has("cut"), "the displaced edge misses")
	await Kit.close(self, m)


func test_iron_edge_conductive_curtain_draws_a_breastplate() -> void:
	var m := await duel()
	await lane(m, 7.8)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var centre := foot_of(f).lerp(foot_of(m.wizard(0).f), 0.5)
	var c := await cast_pair(m, BOOK.iron_edge, "wall", centre)
	if _paid(c, "wall") and t.check(not c.posts.is_empty(), "set in the open"):
		var q: Vector3 = c.posts[c.posts.size() >> 1]
		var marks: Dictionary = c.told
		f.teleport(q + c.flat_aim() * 0.93, true)
		t.check(await until(HZ / 3, func(): return marks.has("drawn_in")), "an iron torso feels the pull before touching an edge")
		t.check(await until(HZ, func(): return marks.has("cut")), "the suspended row catches the approaching plate")
	await Kit.close(self, m)
