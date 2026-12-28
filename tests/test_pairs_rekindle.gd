extends "res://tests/force_heat_kit.gd"
const BATCH := ["rekindle"]


func test_rekindle_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.rekindle), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+time")
	await forms_on_a_man(BATCH)


func test_rekindle_walking_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("rekindle")


func test_rekindle_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("rekindle")


func test_rekindle_coat() -> void:
	await coat_contact("rekindle", "struck_ash")


func test_rekindle_choices() -> void:
	await casting_reason("fire+time")


func test_rekindle_noisy_hand() -> void:
	await noisy_bolts(BATCH)


func test_rekindle_flight_counter() -> void:
	await stop_dart("rekindle", "water", "deflected")


func _ember(m: DuelMatch) -> Node:
	await lane(m, 6.35, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.rekindle, "bolt", f.torso.global_position)
	if not boil_paid(c, "rekindle", "bolt"):
		return null
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("charred")) and is_instance_valid(c), "a live char at the paid hit %s" % [marks.keys()]):
		return null
	return c


func test_rekindle_survives_its_own_first_flame() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, limb: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "fire+time":
			hits.append({"event":h, "part":limb, "impulse":h.momentum()}))
	var c := await _ember(m)
	if c != null:
		var marks: Dictionary = c.told
		var cap: float = c.budget
		var cells: Array = c.wick.filter(func(q): return q.has("surf"))
		if t.check(cells.size() == 1, "one patch on the intact dry robe"):
			var q: Dictionary = cells.front()
			var at_start: float = q.surf.char_of(q.cell)
			# Keep the wearer and the robe live. No forced dousing, new
			# cloth, movement or second spell may supply the echo.
			await Kit.steps(self, HZ / 2)
			print("REKINDLE dry ", q.p.part_name, " initial=",at_start," now=",q.surf.char_of(q.cell)," torn=",q.surf.opened(q.cell)," hits=",hits.size())
			t.check(not q.surf.opened(q.cell) and q.surf.char_of(q.cell) > 0.0 and hits.size() == 1, "the first flame must leave real material for the echo")
			t.check(not ClothLayer.burning(f) and not Fire.is_burning(f), "a gap between the first light and its return")
			if t.check(await until(HZ, func(): return marks.has("relit") and hits.size() == 2), "the dry patch actually returned"):
				t.check(hits[0].part == q.p and hits[1].part == q.p and hits[0].event != hits[1].event, "two separate landed hits on the same limb")
				t.check(float(hits[1].impulse) > 0.0 and hits[0].impulse + hits[1].impulse <= cap + 0.01, "the second hit shares the original budget")
				t.check(ClothLayer.burning(f) or Fire.is_burning(f), "the returning heat is live")
				await Kit.steps(self, HZ)
				t.check(hits.size() == 2, "the dry wearer gets no third hit")
	await Kit.close(self, m)


func test_rekindle_the_ash_follows_the_wearer_once() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "fire+time":
			hits.append({"p":p, "j":h.momentum()}))
	var c := await _ember(m)
	if c != null:
		var marks: Dictionary = c.told
		var first := f.torso.global_position
		var limit := float(c.budget)
		var p: VoxelPart = marks.charred
		var art := []
		c.paint(art)
		t.check(art.size() > 17 and c.wick.any(func(q): return q.kind == "floor"), "a visible tick and a second floor mark")
		Matter.douse_part(p)
		f.teleport(foot_of(f) + Vector3.FORWARD * 2.42, true)
		await Kit.steps(self, HZ / 2)
		t.check(not marks.has("relit") and not ClothLayer.burning(f) and not Fire.is_burning(f), "the first heat went out")
		if t.check(await until(HZ, func(): return marks.has("relit") and hits.size() >= 2), "the old material lights again"):
			t.check((marks.relit as Vector3).distance_to(first) > 1.41 and (marks.relit as Vector3).distance_to(p.global_position) < 0.79, "the glow rides its own cell to the new location")
			t.check(ClothLayer.burning(f) or Fire.is_burning(f), "the second light is actual fire")
			t.check(hits[0].p == hits[1].p and float(hits[1].j) <= float(hits[0].j) * Tuning.f("combo.payload_share") + 0.01 and hits[0].j + hits[1].j <= limit + 0.01, "one payload and no free damage")
		Matter.douse_part(p)
		await Kit.steps(self, HZ + 22)
		t.check(hits.size() == 2 and marks.has("rose") and not Fire.is_burning(f) and not ClothLayer.burning(f), "ground returns separately, the second douse wins")
	await Kit.close(self, m)


func test_rekindle_chaos_water_and_lost_cloth() -> void:
	for counter in ["chaos", "pool", "tear"]:
		var m := await duel()
		var f := m.wizard(1).f
		var c := await _ember(m)
		if c != null:
			var marks: Dictionary = c.told
			var p: VoxelPart = marks.charred
			Matter.douse_part(p)
			if counter == "chaos":
				pairs_of(m).touch("chaos", "bolt", p.global_position)
				t.check(marks.has("scrambled") and c.wick.is_empty(), "Chaos scrambled the return")
			elif counter == "pool":
				pairs_of(m).water_floor.lay(foot_of(f), 2.14, 3.0)
				t.check(pairs_of(m).soaked(foot_of(f)), "the ground is really wet")
			else:
				var cells: Array = c.wick.filter(func(q): return q.has("surf"))
				if t.check(not cells.is_empty(), "a real cloth cell was marked"):
					t.check(cells[0].surf.open_cell(cells[0].cell), "tear away the marked piece")
			await Kit.steps(self, HZ + 24)
			t.check(not marks.has("relit") and not ClothLayer.burning(f) and not Fire.is_burning(f), "no replay after " + counter)
			if counter == "pool":
				t.check(marks.has("wet_ash") and marks.has("washed"), "soaking saves both the wearer and the floor")
			if counter == "tear":
				t.check(marks.has("lost_ash"), "the tick died with its own cloth")
		await Kit.close(self, m)


func test_rekindle_a_dry_wooden_prop() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 2.21, 1.64)
	var at := Vector3(0.0, 0.0, 5.0)
	var plank := Breakable.make(m.court, "ac_low_wall", "wood", at, 0.0, box, UP * 1.105, [], {}, false, 4.0)
	plank.has_chunk_model = false
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK.rekindle, "bolt", at + UP)
	if boil_paid(c, "rekindle", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("kindled")), "real wooden fuel catches"):
			var state := Matter.current.prop_state(plank)
			Matter.current.surface.contact(Matter.current, plank, at + UP, -0.5, 0.0)
			t.check(not state.burning and state.wet < Tuning.f("matter.douse_wet"), "the plank is out but dry")
			t.check(await until(HZ + 24, func(): return marks.has("wood_again")) and state.burning, "the plank itself relights")
	await Kit.close(self, m)


func test_rekindle_imbue_doused_once() -> void:
	var m := await lab_match(BOOK.rekindle, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.rekindle, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if boil_paid(c, "rekindle", "imbue"):
		var marks: Dictionary = c.told
		var first := float(c.coat)
		pairs_of(m).touch("water", "bolt", me.torso.global_position)
		t.check(marks.has("doused") and c.coat <= 0.0, "a doused mantle cannot answer now")
		if t.check(await until(HZ + 15, func(): return marks.has("coat_back")) and is_instance_valid(c), "one return"):
			t.check(c.coat < first, "the original expiry still applies")
			pairs_of(m).touch("water", "bolt", me.torso.global_position)
			t.check(c.coat <= 0.0 and c.dark_until <= 0.0, "the mantle cannot recur")
	await Kit.close(self, m)


func test_rekindle_coat_real_creature_and_stray() -> void:
	await boil_director_contact("rekindle")
