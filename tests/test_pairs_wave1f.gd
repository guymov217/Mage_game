extends "res://tests/pair_wave_kit.gd"
## Wave 1F, Blades then Fire. The paid player and bot paths own the contact.
const BATCH := ["searing"]
const Support := preload("res://scripts/duel/double_support.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
const Art := preload("res://scripts/duel/pairs/searing_art.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_the_lips_run_outward_water_stops_the_fire_and_life_waits() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.caster_id == 0:
			hits.append([h, p.bleed, p.artery]))
	var c := await cast_pair(m, BOOK.searing, "bolt", f.torso.global_position)
	if t.check(c != null, "the wand paid for Blades then Fire"):
		t.check(m.casters[0].pool.mana < Tuning.f("mana.max"), "paid from the caster's own pool")
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("seared")), "the hot edge landed"):
			var p: VoxelPart = told.seared
			t.eq(hits.size(), 1, "one blow, no invisible second hit")
			if not hits.is_empty():
				var h: HitEvent = hits[0][0]
				t.check(h.kind == "cut" and SpellHits.edge_of(h).length() > 0.15, "an edge, not a point")
				t.check(float(hits[0][1]) == 0.0 and float(hits[0][2]) == 0.0, "the new cut does not bleed")
			var seam: Dictionary = c.seams[0]
			await Kit.steps(self, 14)
			t.check(int(seam.seed) > 0 and not seam.cold, "the slit's two lips start at the centre")
			var pos := Lips.place(seam)
			pairs_of(m).touch("water", "splash", pos + Vector3.RIGHT * 2.0)
			t.check(not seam.cold, "a splash elsewhere cannot reach this seam")
			pairs_of(m).touch("water", "splash", pos)
			var stopped := int(seam.seed)
			await Kit.steps(self, 32)
			t.check(told.has("doused") and seam.cold and int(seam.seed) == stopped, "water stops both fronts, including unlit ends")
			t.check(SpellHits.cauterized(p), "water does not heal a cut")
			# An older wound on this limb cannot be closed until the surface cools.
			p.bleed = 0.23
			Support._mend(m.court, f, 0.0)
			t.check(p.bleed > 0.0, "Life waits on this limb")
			t.check(await until(4 * HZ, func(): return not SpellHits.cauterized(p)), "the char cools by physics time")
			p.bleed = 0.23
			Support._mend(m.court, f, 0.0)
			t.eq(p.bleed, 0.0, "Life can close it again")
	await Kit.close(self, m)


func test_water_can_open_a_real_gap_in_the_hot_curtain() -> void:
	var m := await plain()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var centre := foot_of(f).lerp(foot_of(m.wizard(0).f), 0.5)
	var c := await cast_pair(m, BOOK.searing, "wall", centre)
	if t.check(c != null and c.posts.size() >= 5, "a row of hot blades"):
		var count: int = c.posts.size()
		var mid: Vector3 = c.posts[count >> 1]
		var edge: Vector3 = c.posts[0]
		pairs_of(m).touch("water", "splash", mid + UP)
		t.check(c.posts.size() > 0 and c.posts.size() < count, "only the splashed section goes")
		f.teleport(mid, true)
		await Kit.steps(self, HZ / 3)
		t.check(c.struck.is_empty(), "the gap is safe")
		f.teleport(edge, true)
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("seared")), "the remaining edge can still cut")
	await Kit.close(self, m)


func test_earth_turns_the_actual_edge_away_and_spends_no_extra_blow() -> void:
	var m := await plain()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.searing, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1, "only one swept blade"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("earth", "blunt", p.pos, 3.0, p.pos + Vector3.FORWARD)
		t.check(p.vel.length() < before.length() * 0.5 and p.vel.angle_to(before) > 0.3, "earth blunts and deflects")
		var told: Dictionary = c.told
		await Kit.steps(self, HZ * 2)
		t.check(not told.has("cut"), "a missed cast cannot seed a slit on the marked wizard")
	await Kit.close(self, m)


func test_the_ward_leaves_no_hot_slit() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var ward := DuelWard.of_fighter(f)
	if t.check(ward != null, "his Ward is present"):
		ward.press(true)
		var c := await cast_pair(m, BOOK.searing, "bolt", f.torso.global_position)
		if t.check(c != null, "a paid cast at the raised Ward"):
			var told: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return told.has("ward")), "the pane takes the blade")
			t.check(not told.has("seared") and not told.has("cut"), "no hot blade behind it")
		ward.press(false)
	await Kit.close(self, m)


func test_the_blade_has_a_spinning_highlight_on_its_cutting_side() -> void:
	var first := Art.flying(0.0, 14.0, 0.0, 0.18)
	var next := Art.flying(0.08, 14.0, 0.0, 0.18)
	t.check(first.size() > 30 and first != next, "the crescent changes even at a fixed speed")
	t.check(absf(absf(Art.edge(Vector3.FORWARD, 0.0).y) - 0.5) < 0.01, "thirty degree tilt")


func test_imperfect_blade_pairs_launch_on_the_first_try() -> void:
	await noisy_bolts(["searing", "wet_line", "cleaver", "scythe", "frostbite"])


## Drop all colours and project the actual voxels against the same image
## plane. Equal silhouettes cannot pass merely by using different palettes.
func test_the_blade_walls_have_different_shapes_at_twelve_metres() -> void:
	var masks := {}
	for id: String in ["searing", "wet_line", "cleaver", "scythe", "frostbite"]:
		var m := await plain()
		await lane(m, 7.0)
		var centre := m.wizard(1).f.torso.global_position.slide(UP) - Vector3.RIGHT * 2.0
		var c := await cast_pair(m, BOOK[id], "wall", centre)
		await Kit.steps(self, 42)
		if not t.check(is_instance_valid(c) and c.spec.form == "wall", id + " wall is standing"):
			await Kit.close(self, m)
			continue
		var cubes := []
		c.paint(cubes)
		var mask := {}
		var forward: Vector3 = c.flat_aim()
		var right := forward.cross(UP)
		for block: Array in cubes:
			var d: Vector3 = block[0] - centre
			var scale_px := 180.0 / maxf(1.0, 12.0 + d.dot(forward))
			var at := Vector2(d.dot(right), d.y - 1.0) * scale_px
			var r := maxf(0.5, float(block[1]) * 0.5 * scale_px)
			for x in range(floori(at.x - r), ceili(at.x + r)):
				for y in range(floori(at.y - r), ceili(at.y + r)):
					mask[Vector2i(x, y)] = true
		t.check(mask.size() > 10, id + " has a visible silhouette")
		for other: String in masks:
			var prior: Dictionary = masks[other]
			var common := 0
			for cell: Vector2i in mask:
				common += int(prior.has(cell))
			var ratio := float(common) / maxi(1, mask.size() + prior.size() - common)
			print("WALL MASK ", id, " ", other, " ", ratio)
			t.check(ratio < 0.80, "%s and %s should differ without colour" % [id, other])
		masks[id] = mask
		await Kit.close(self, m)
