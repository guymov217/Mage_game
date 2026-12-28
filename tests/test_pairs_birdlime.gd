extends "res://tests/lime_kit.gd"
const ID := "birdlime"
const ORDER := "telekinesis+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_real_glued_wand_can_be_unmade() -> void:
	await glued_hand(ID)


func test_catching_wall_and_growing_pillar() -> void:
	await real_curtain(ID, "wall")
	await real_curtain(ID, "raise")


func test_bot_opportunities() -> void:
	await lime_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_one_load_can_weigh_the_wizard_without_grabbing_the_wizard() -> void:
	var m := await duel()
	await lane(m, 6.92, 5.0)
	var f := m.wizard(1).f
	var origin := foot_of(m.wizard(0).f) + UP * 0.143 + Vector3.BACK * 0.71
	var stone := loose(m, origin, 1.19)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var reactions := []
		c.body_affected.connect(func(who: Fighter) -> void:
			if who == f and is_instance_valid(Knockback.current):
				reactions.append(Knockback.current.gripped(f)))
		if t.check(await until(HZ, func(): return notes.has("attached")) and is_instance_valid(c) and c.bonds.has(f.get_instance_id()), "the adhesive survived its own recoil"):
			t.check(stone.state == SolidPieces.GONE and reactions == [false], "one physical load and no grab of its wearer")
			var q: Dictionary = c.bonds[f.get_instance_id()]
			t.check(q.stock.size() == 1 and is_equal_approx(float(q.load), 1.19) and q.p == notes.contact, "that load is on the paid contact")
			pairs_of(m).touch("water", "bolt", c.centre(q))
			t.check(notes.has("washed") and not f.has_meta(&"resin_burden") and not Knockback.current.gripped(f), "washing leaves no hidden hold")
	await Kit.close(self, m)


func test_one_paid_hand_no_magnetic_feed_and_one_clean_release() -> void:
	for mode: String in ["water", "cut", "blunt", "reverse"]:
		var m := await duel()
		await lane(m, 6.92, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var start := foot_of(me) + UP * 0.143 + Vector3.BACK * 0.71
		var stone := loose(m, start, 2.19)
		var spare := loose(m, foot_of(f) + UP * 0.136 + Vector3.FORWARD)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "a single linear throw"):
			var notes: Dictionary = c.told
			var shot: SolidPieces.Piece = c.thrown[0]
			t.check(shot.g == 0.0 and shot.vel.normalized().dot(c.ev.aim_dir) > 0.999 and stone.state == SolidPieces.GONE, "one physical object gripped along the aim")
			if t.check(await until(HZ, func(): return notes.has("attached")), "load survives arrival"):
				await Kit.steps(self, 22)
				if t.check(c.bonds.has(f.get_instance_id()), "actual glued limb"):
					var h: Dictionary = c.bonds[f.get_instance_id()]
					var p: VoxelPart = h.p
					var mass := p.mass
					var at: Vector3 = c.centre(h)
					var load_kg: float = h.load
					t.check(h.stock.size() == 1 and is_equal_approx(load_kg, 2.19) and spare.state == SolidPieces.REST, "the cargo was thrown, not attracted on arrival")
					if mode == "water":
						pairs_of(m).touch("water", "bolt", at)
						t.check(notes.has("washed"), "water loosens the smear")
					elif mode == "reverse":
						pairs_of(m).alchemy_contact(at)
						t.check(notes.has("undone"), "reversed alchemy clears the exact bond")
					elif mode == "cut":
						pairs_of(m).touch("blades", "cut", at, 0.0, at - UP * 0.17)
						t.check(notes.has("cut"), "blade through the adhesive")
					else:
						var e := HitEvent.new()
						e.caster_id = me.slot
						e.kind = "blunt"
						e.school = "earth"
						e.velocity = Vector3.RIGHT * (Tuning.f("combo.birdlime.bond") + 0.17)
						e.mass_kg = 1.0
						e.point = at
						HitQueue.current.push(e, f, p, e.momentum(), at, 672, Vector3.RIGHT)
						m.court.hits.drain()
						t.check(notes.has("smashed"), "real blow on the glued part")
					t.check(notes.has("dropped") and c.bonds.is_empty() and is_equal_approx(p.mass, mass - load_kg), "exact mass restored and object dropped once")
					c.unmake(at, 1.0)
					t.check(is_equal_approx(p.mass, mass - load_kg), "no double refund")
		await Kit.close(self, m)


func test_no_stock_grips_floor_and_arcane_releases_the_throw() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "visible empty-yard projectile"):
		var shot: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(notes.has("slab") and not notes.has("borrowed"), "the fallback pries out one paving chip")
		pairs_of(m).touch("arcane", "bolt", shot.pos)
		await Kit.steps(self, HZ)
		t.check(notes.has("deflected") and shot.state == SolidPieces.GONE and not notes.has("pressure"), "no second invisible hand")
	await Kit.close(self, m)


func test_refused_body_returns_the_grabbed_stone_without_a_bond() -> void:
	var m := await duel()
	await lane(m, 6.92, 5.0)
	var f := m.wizard(1).f
	var stone := loose(m, foot_of(m.wizard(0).f) + UP * 0.143 + Vector3.BACK * 0.71, 2.19)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1 and stone.state == SolidPieces.GONE, "the original loose stone entered this paid shot"):
		var marks: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown[0]
		var receiver := []
		m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
			if piece == shot and hit.get("first", false) and hit.get("fighter") == f:
				receiver.append(hit.part)
				f.untouchable = true)
		if t.check(await until(HZ, func(): return marks.has("dropped")), "the stone returned to physics"):
			t.eq(receiver.size(), 1, "the loose object reached the intended body once")
			t.check(not marks.has("pressure") and not marks.has("glued") and not marks.has("attached") and not f.has_meta(&"resin_burden"), "no debuff on an immune body")
		f.untouchable = false
	await Kit.close(self, m)
