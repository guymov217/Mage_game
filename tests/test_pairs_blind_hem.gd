extends "res://tests/pair_robe_kit.gd"
const BATCH := ["blind_hem"]


func test_every_inside_edge_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_inside_edge_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("blind_hem")


func test_the_rival_can_thread_the_needle() -> void:
	await from_the_other_seat(BATCH)


func test_one_hidden_cut_and_a_late_stain() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var before := _voxels(f)
	var holes := _open_cells(f)
	var impacts := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "shadow+blades":
			impacts.append({"h": h, "limb": p, "res": res, "bleed": p.bleed}))
	var c := await cast_pair(m, BOOK.blind_hem, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "one paid drawing"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("nick") and not impacts.is_empty()), "the cut actually lands"):
			var hit: Dictionary = impacts[0]
			var p: VoxelPart = hit.limb
			var h: HitEvent = hit.h
			var res: Dictionary = hit.res
			t.check(h.caster_id == m.wizard(0).f.slot and h.kind == "cut" and h.school == "blades", "real edge credited to its author")
			t.check(h.has_meta(&"bone_safe") and not h.can_sever and res.severed.is_empty() and not p.fractured, "surface only")
			t.check(res.dmg > 0.0 and hit.bleed > 0.0 and _voxels(f) < before, "real skin, damage and bleed")
			t.check(not res.has("cloth") and _open_cells(f) == holes and not events.has("stain"), "no slit or immediate stain")
			t.check(await until(3 * HZ, func(): return events.has("stain")), "the blot follows its limb")
			t.check(impacts.size() == 1 and events.stain == p and _open_cells(f) == holes, "the stain is visual only")
	await Kit.close(self, m)


func test_a_rigid_cuirass_stops_the_edge() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	t.check(f.armor_cells(["torso"]).on > 0, "a real plate")
	var cells := _voxels(f)
	var c := await cast_pair(m, BOOK.blind_hem, "wall", foot_of(f))
	if t.check(is_instance_valid(c), "drew a curtain at his feet"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("plate") and not events.has("nick") and _voxels(f) == cells, "rigid armour protects the skin")
		t.check(c.struck.is_empty() and c.left_for(f) == c.budget, "no retry on a neighbouring stitch")
	await Kit.close(self, m)


func test_ward_prevents_a_nick() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.blind_hem)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid from the far seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("nick") and not events.has("paid_off"), "Ward catches the needle")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_light_bends_the_dark_thread_once() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.blind_hem, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty(), "one live projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("light", "flash", p.pos)
		var after := p.vel
		t.check(c.told.has("turned") and c.look.bright and before.angle_to(after) > 0.45 and after.length() < before.length(), "a revealed wisp loses its line")
		pairs_of(m).touch("light", "flash", p.pos)
		t.check(p.vel.is_equal_approx(after), "the same wisp cannot be steered again")
	await Kit.close(self, m)
