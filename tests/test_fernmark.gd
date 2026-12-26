extends "res://tests/pair_robe_kit.gd"
const BATCH := ["fernmark"]


func test_fernmark_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.fernmark), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "lightning+blades")
	await forms_on_a_man(BATCH)


func test_fernmark_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("fernmark")


func test_fernmark_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "lightning" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "lightning+blades":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_fernmark_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.fernmark)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_fernmark_bot_waits_for_conduction() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "lightning+blades")
		t.check(not offered.call(), "dry ground")
		pairs_of(m).water_floor.lay(foot_of(m.wizard(0).f), 0.8, 3.0)
		t.check(offered.call(), "conductive puddle")
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_fernmark_one_entrance_then_real_delayed_non_severing_cuts() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var blows := _observe(m, f)
	var c := await cast_pair(m, BOOK.fernmark, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var cap: float = c.budget
		await Kit.steps(self, HZ / 3)
		t.check(marks.has("entry") and int(marks.get("leaves", 0)) > 1, "a seeded branching figure")
		var art := []
		if is_instance_valid(c):
			c.paint(art)
		t.check(art.size() > 10, "the cooling scar stays after the flash")
		if t.check(blows.size() > 1, "separate contacts in the hit queue"):
			t.check(blows.front().charge > 0.0 and blows.front().school == "lightning", "entry jolt first")
			var j := 0.0
			var cuts := 0
			for h: Dictionary in blows:
				t.check(h.safe and not h.sever, "never severs")
				j += float(h.j)
				if h.kind == "cut" and h.school == "blades":
					cuts += 1
			t.check(cuts > 0 and cuts <= Tuning.i("combo.fernmark.branches"), "limited fan of blade cuts")
			t.check(j <= cap + 0.001, "one impulse allowance")
	await Kit.close(self, m)


func test_fernmark_held_growth_uses_only_one_allowance() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.fernmark, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var beats: Dictionary = c._beats
		var marks: Dictionary = c.told
		var paid: Dictionary = c._given
		var cap: float = c.budget
		for i in HZ:
			aim_at(m, f.torso.global_position)
			await Kit.steps(self, 1)
		var id := f.get_instance_id()
		t.check(int(beats.get(id, 0)) >= 2, "more than one beat")
		t.check(int(marks.get("leaves", 0)) <= Tuning.i("combo.fernmark.branches"), "a growing pattern rather than repeated full figures")
		t.check(float(paid.get(id, INF)) <= cap + 0.001, "all beats pooled")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_fernmark_earth_opens_a_gap_in_the_live_fronds() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.fernmark, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall") and t.check(c.poles.size() > 4, "separate fronds"):
		var n: int = c.poles.size()
		var gap: Vector3 = c.poles[n / 2]
		await Kit.steps(self, HZ)
		var before := []
		c.paint(before)
		pairs_of(m).touch("earth", "blunt", gap)
		var after := []
		c.paint(after)
		t.check(c.told.has("grounded") and not c.poles.has(gap) and c.poles.size() < n, "earth breaks the middle")
		t.check(after.size() > 25 and after.size() < before.size(), "the other fronds stay lit")
	await Kit.close(self, m)


func test_fernmark_a_hole_in_the_plate_reopens_the_surface() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var p := f.torso
	var leaves := preload("res://scripts/duel/pairs/fern_surface.gd")
	var existing: Array = p.get_meta(&"armor", [])
	var plate := {"id": "cuirass", "mat": "iron", "pts": [Vector3.BACK * p.half_ext.z], "on": PackedByteArray([1])}
	var at := p.to_global(plate.pts[0])
	var reach := float(Tuning.value("lab.fernmark").plate_m)
	# Only a local probe of the actual armour lookup. No test strike or
	# physics tick runs while this one-cell fixture is in place.
	p.set_meta(&"armor", [plate])
	t.check(leaves.covered(f, p, at, reach), "an intact plate blocks the fern")
	plate.on[0] = 0
	t.check(not leaves.covered(f, p, at, reach), "a missing cell leaves bare skin")
	p.set_meta(&"armor", existing)
	await Kit.close(self, m)
