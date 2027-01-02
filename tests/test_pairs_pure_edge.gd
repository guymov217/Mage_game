extends "res://tests/force_edge_kit.gd"
const ID := "pure_edge"
const ORDER := "blades+arcane"


func test_every_ending_in_the_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_every_ending_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_sleeve_sender_and_bystander() -> void:
	await edge_guard(ID)
	await edge_beast(ID, false)
	await edge_beast(ID, true)


func test_bot_opportunities() -> void:
	await force_edge_bot(ORDER)


func test_actual_lorica_bypassed_only_until_space_unbinds() -> void:
	for plain_: bool in [false, true]:
		var m := await duel()
		var f := await equipped_edge(m, ["lorica"])
		var plates := f.armor_cells(["torso"])
		var lost0 := _open_cells(f)
		t.check(int(plates.on) > 0, "real torso plates")
		var events := edge_report(m, f, ORDER)
		var c := await cross_wall(m, f, ID, "space" if plain_ else "")
		if is_instance_valid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return not events.is_empty()), "a paid edge hits the breastplate"):
				var hit: HitEvent = events[0].h
				var result: Dictionary = events[0].res
				t.check(hit.kind == "cut" and hit.school == "blades" and result.get("armor", false), "the plate actually intercepted it")
				t.check(float(hit.get_meta(&"depth_k")) == c.by_size("depth"), "the base size depth does not grow")
				t.check(result.get("pure_through", false) != plain_ and hit.has_meta(&"pure_edge") != plain_, "force only on the current hit")
				if plain_:
					t.check(marks.has("unbound") and marks.has("ordinary") and not marks.has("through_plate"), "Space restores ordinary protection")
				else:
					t.check(marks.has("through_plate") and not result.get("stopped", false), "full eligible edge survives the plate")
					t.check(int(f.armor_cells(["torso"]).on) < int(plates.on), "not a cosmetic score")
					t.check(_open_cells(f) > lost0 and absf(SpellHits.edge_of(hit).normalized().y) < 0.01, "flat slit across the robe")
					var ordinary := HitEvent.new()
					ordinary.kind = "cut"
					ordinary.school = "blades"
					ordinary.velocity = hit.velocity
					ordinary.mass_kg = hit.mass_kg
					ordinary.point = hit.point
					t.check(not SpellHits.hit_dict(ordinary, f.torso).has("pure_edge") and not f.torso.has_meta(&"pure_edge"), "no later blade inherits the permission")
		await Kit.close(self, m)


func test_bare_target_uses_ordinary_depth_and_the_shared_sever_ledger() -> void:
	var m := await duel()
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var hits := edge_report(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if boil_paid(c, ID, "beam"):
		var depth: float = c.by_size("depth")
		var spent: Dictionary = c._given
		var cap: float = c.budget
		await Kit.steps(self, HZ + HZ / 2)
		var severed := 0
		for e: Dictionary in hits:
			var h: HitEvent = e.h
			t.check(h.has_meta(&"pure_edge") and is_equal_approx(float(h.get_meta(&"depth_k")), depth), "steady full plane at ordinary depth")
			severed += e.res.get("severed", []).size()
		t.check(hits.size() >= 2 and severed <= 1 and float(spent.get(f.get_instance_id(), 0.0)) <= cap + 0.001, "one ledger across a held beam")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_counters_in_flight() -> void:
	await flying_counter(ID, ORDER, "earth", "blunted")
	await flying_counter(ID, ORDER, "space", "unbound")


func test_raise_aims_at_a_live_cap_with_a_real_sweep() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.9, 5.0)
	var f := m.wizard(1).f
	var reports := edge_report(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "raise", foot_of(f) - Vector3.RIGHT * 1.85)
	if boil_paid(c, ID, "raise"):
		var marks: Dictionary = c.told
		var at := f.head.global_position
		t.check(await until(HZ, func(): return marks.has("hunted")), "the hunting edge launched")
		if marks.has("hunted"):
			t.check(at.distance_to(marks.hunted) < 0.36, "aim at the head instead of the chest")
		if t.check(await until(HZ, func(): return not reports.is_empty()), "the shot reached a body"):
			t.check(reports[0].h.has_meta(&"pure_edge") and reports[0].res.get("severed", []).is_empty(), "first fresh hit is still stage one")
	await Kit.close(self, m)


## A real thing of the yard with a model of pieces, set in the lane.
func _thing(m: DuelMatch, at: Vector3, tall := 1.0) -> Breakable:
	var b = preload("res://tests/wave1c_kit.gd").tall_thing(m.court, at, tall)
	t.check(b != null, "a thing tall enough")
	return b


func test_a_thing_stands_whole_for_a_second_and_then_its_upper_half_slides_off() -> void:
	var m = await duel()
	await lane(m, 7.0, 5.0)
	var f = m.wizard(1).f
	var b = _thing(m, foot_of(m.wizard(0).f).lerp(foot_of(f), 0.45), 1.4)
	if b == null:
		return
	var had = b._chunks.size()
	var c = await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("standing")), "cut"):
			var where = b.global_position
			t.check(await until(HZ / 2, func(): return not c.struck.is_empty()), "the plane goes on to the man behind it (%s)" % [marks.keys()])
			await Kit.steps(self, HZ / 2)
			t.check(is_instance_valid(b) and not b.broken and b._alive_count() == b._chunks.size() and b.global_position == where and not marks.has("slides"), "for a while nothing has happened (%s)" % [[b.model, b.broken, b._alive_count(), b._chunks.size(), b.global_position - where, marks.keys()] if is_instance_valid(b) else "gone"])
			if t.check(await until(HZ, func(): return marks.has("slides")), "then the upper half goes"):
				var top: RigidBody3D = marks.slides
				var from = top.global_position
				await Kit.steps(self, HZ / 3)
				var went = top.global_position - from
				t.check(went.length() > 0.12 and went.length() < 0.5 and absf(went.y) < 0.12, "slowly, along the cut (%.2f, %.2f)" % [went.length(), went.y])
				t.check(await until(3 * HZ, func(): return marks.has("falls")), "and falls")
				t.check(not is_instance_valid(b) or b.broken or b._alive_count() < had or not b._chunks.is_empty(), "the foot stays")
	await Kit.close(self, m)


func test_a_wall_that_carries_only_takes_the_line() -> void:
	var m = await duel()
	await lane(m, 7.0, 5.0)
	var c = await cast_pair(m, BOOK[ID], "nova", m.wizard(1).f.torso.global_position)
	if boil_paid(c, ID, "nova"):
		var stone: Array = Breakable.all.filter(func(b): return is_instance_valid(b) and b.masonry and not b.broken and m.court.is_ancestor_of(b))
		if t.check(not stone.is_empty(), "masonry in the yard"):
			var b: Breakable = stone[0]
			t.check(not c.still.mark(b, b.global_position + UP * 0.2, UP, Vector3.RIGHT), "no part of it moves")
			await Kit.steps(self, HZ * 3 / 2)
			t.check(is_instance_valid(b) and not b.broken, "it stands")
	await Kit.close(self, m)


func test_what_is_thrown_at_the_wearer_comes_in_two() -> void:
	var m = await lab_match(BOOK[ID])
	await lane(m, 6.0, 5.0)
	var own = m.wizard(0).f
	var c = await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if boil_paid(c, ID, "imbue"):
		var took = []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
			if who == own:
				took.append(h))
		var p = stone_at(m, own.torso.global_position)
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("in_two")), "the stone is parted before it reaches him")
		await Kit.steps(self, HZ / 4)
		t.check(p.state == SolidPieces.GONE and took.is_empty() and c.coat <= 0.0, "once, and he is not hit")
	await Kit.close(self, m)
